--!nonstrict
-- Pomodoro's component definition: views, lifecycle hooks and activity. The session record
-- (session.luau) lives in instance.state.record and in the instance's store, so a reload or a
-- restart carries on where it was. A timer marks a running phase done at its deadline, which
-- puts an alert in the activity: Signpost shows it as a notice, also while the island is hidden.
--   deps = { ui, omniwm, now? }: OmniShell's globals (component.luau), fakes in tests; `now`
--   gives Unix time (default os.time).

local session = require("./session")

local KEY = "session"
local FOCUS = "#ff6347" -- tomato
local BREAK = "#30d158" -- the system green
local IDLE = "#ffffffa6" -- on the black strip
local STRIP_TEXT = "#ffffff"

return function(deps)
    local ui, omniwm = deps.ui, deps.omniwm
    local clock = deps.now or os.time
    local arm

    local function optionsOf(instance)
        return session.options(instance and instance.options)
    end

    local function cancel(instance)
        local state = instance.state
        if state.timer then
            state.timer:cancel()
            state.timer = nil
        end
    end

    local function save(instance)
        local ok, err = omniwm.store.set(KEY, instance.state.record)
        instance.state.saveError = if ok == false or (ok == nil and err) then tostring(err) else nil
    end

    -- Keeps `record`, restarts the timer for it and saves it.
    local function set(instance, record)
        if record == instance.state.record then return end
        instance.state.record = record
        cancel(instance)
        arm(instance)
        save(instance)
    end

    -- A timer to the running phase's deadline; a deadline already past makes it done now.
    arm = function(instance)
        local state = instance.state
        local record = state.record
        if state.timer or not record or record.status ~= "running" then return end
        local now = clock()
        local ticked = session.tick(record, now)
        if ticked ~= record then
            set(instance, ticked)
            return
        end
        local timer, err = omniwm.after(math.max(0.01, record.deadline - now), function()
            if state.record ~= record then return end
            state.timer = nil
            arm(instance)
        end)
        state.timer = timer
        if not timer then omniwm.log("signpost-pomodoro: timer: " .. tostring(err)) end
    end

    local function init(instance)
        instance.state.timer = nil
        instance.state.record = session.load(omniwm.store.get(KEY), optionsOf(instance))
        arm(instance)
    end

    -- The record as it stands now (a phase whose time is up shows as done before its timer fires),
    -- and the time. Reading ctx.data.seconds only while running keeps idle views still.
    local function current(ctx)
        local record = ctx.instance.state.record or session.new(optionsOf(ctx.instance))
        local now = if record.status == "running" then (ctx.data.seconds or clock()) else clock()
        return session.tick(record, now), now
    end

    local function act(change)
        return function(next)
            local instance = next.instance
            local opts = optionsOf(instance)
            local now = clock()
            local record = session.tick(instance.state.record or session.new(opts), now)
            set(instance, change(record, opts, now))
        end
    end
    local toggle = act(session.toggle)
    local start = act(session.start)
    local skip = act(function(r, opts) return session.advance(r, opts) end)
    local reset = act(function(r, opts) return session.reset(r, opts) end)

    local function colorOf(record)
        if record.status == "idle" then return IDLE end
        return if record.phase == "focus" then FOCUS else BREAK
    end

    local function symbolOf(record)
        if record.status == "paused" then return "pause.fill" end
        if record.status == "done" then return "checkmark" end
        return if record.phase == "focus" then "timer" else "cup.and.saucer.fill"
    end

    local function compact(ctx)
        local record, now = current(ctx)
        local opts = optionsOf(ctx.instance)
        local color = colorOf(record)
        return ui.row{ gap = 5, center = true,
            ui.symbol{ name = symbolOf(record), size = 11, weight = "semibold", color = color },
            ui.text{ text = session.format(session.remaining(record, opts, now)), size = 12, weight = "medium",
                color = if record.status == "idle" then IDLE else STRIP_TEXT, reserve = "00:00" } }
    end

    local function button(key: string, symbol: string, help: string, onClick, accent: string?)
        return ui.box{ key = key, w = 40, h = 40, radius = 20, center = true, cursor = "pointer", help = help,
            fill = accent or "#8080802e", hover = if accent then nil else "#80808047", pressScale = 0.94,
            onClick = onClick,
            ui.symbol{ name = symbol, size = 15, weight = "semibold", color = if accent then "#ffffff" else "foreground" } }
    end

    local function expanded(ctx)
        local record, now = current(ctx)
        local opts = optionsOf(ctx.instance)
        local color = colorOf(record)
        local controls = { key = "controls", gap = 10, center = true }
        if record.status == "done" then
            controls[#controls + 1] = ui.box{ key = "next", h = 40, pad = 14, radius = 20, center = true, cursor = "pointer",
                fill = if record.phase == "focus" then BREAK else FOCUS, pressScale = 0.96, onClick = start,
                ui.text{ text = session.nextLabel(record, opts), size = 13, weight = "semibold", color = "#ffffff" } }
        else
            local running = record.status == "running"
            controls[#controls + 1] = button("toggle", if running then "pause.fill" else "play.fill",
                if running then "Pause" elseif record.status == "paused" then "Resume" else "Start", toggle,
                if record.phase == "focus" then FOCUS else BREAK)
            controls[#controls + 1] = button("skip", "forward.end.fill",
                if record.phase == "focus" then "Skip to the break" else "Skip to focus", skip)
        end
        controls[#controls + 1] = button("reset", "arrow.counterclockwise", "Start over", reset)
        local rows = { key = "pomodoro", gap = 8, center = true,
            ui.text{ key = "label", text = session.label(record, opts), size = 12, weight = "medium", color = "secondaryForeground" },
            ui.text{ key = "time", text = session.format(session.remaining(record, opts, now)), size = 44, weight = "light",
                color = if record.status == "idle" then "foreground" else color, reserve = "00:00" },
            ui.row(controls) }
        local err = ctx.instance.state.saveError
        if err then
            rows[#rows + 1] = ui.text{ key = "error", text = "Not saved: " .. err, size = 11, color = "#ff453a", maxWidth = 320 }
        end
        return ui.column(rows)
    end

    return {
        init = init,
        deinit = cancel,
        activity = function(ctx)
            local record = ctx.instance.state.record
            if not record then return { priority = 0 } end
            return session.activity(record, optionsOf(ctx.instance), clock())
        end,
        views = { compact = compact, expanded = expanded },
    }
end
