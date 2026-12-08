--!nonstrict
-- Pomodoro's component definition: views, lifecycle hooks and activity. The session record
-- (session.luau) lives in instance.state.record and in the instance's store, so a reload or a
-- restart carries on where it was. A timer marks a running phase done at its deadline, which
-- puts an alert in the activity: Signpost shows it as a notice, also while the island is hidden.
--   deps = { ui, omniwm, now? }: OmniShell's globals (component.luau), fakes in tests; `now`
--   gives Unix time (default os.time).

local session = require("./session")
local motivation = require("./motivation")
local discipline = require("./discipline")

local KEY = "session"
local CADENCE_KEY = "cadence" -- "deep" while deep work is on; else the component's options
-- Signpost's config half sets this shell var to "<unix time>:<seconds away>" when the Mac is
-- back in use after a lock, sleep or idle time (config/signpost/presence.luau).
local PRESENT_VAR = "signpost.pomodoro.present"
local PRESENT_KEY = "present"
-- A presence older than this (seconds) is from before a reload: not acted on.
local PRESENT_FRESH = 120

-- OLED Dynamic Island palette (drawn on pure black).
local FOCUS = "#ff5232" -- warm tomato coral
local SHORT = "#30d158" -- system green
local LONG = "#38d2c0" -- calm teal
local PAUSED = "#ffd60a" -- system amber
local TEXT = "#ffffff"
local SECONDARY = "#ffffffb8"
local MUTED = "#ffffff66"
local STRIP_IDLE = "#ffffff99"
-- Buttons as the macOS 27 UI Kit's push buttons on glass: white 12% + 5%, pressed 12% + 13%.
local SURFACE = "#ffffff2a"
local SURFACE_HOVER = "#ffffff3d"
local TRACK = "#ffffff1c"
local DARK_INK = "#09120c"
local PRESS = { response = 0.24, bounce = 0.28 }

local PANEL_INNER_W = 336
local DIAL_SIZE = 112
local RIGHT_W = PANEL_INNER_W - DIAL_SIZE - 18

local PHASES: { { id: session.Phase, label: string } } = {
    { id = "focus", label = "Focus" },
    { id = "short", label = "Short" },
    { id = "long", label = "Long" },
}

local function circlePath(cx: number, cy: number, r: number): string
    return string.format("M%.1f %.1f A%.1f %.1f 0 1 1 %.1f %.1f A%.1f %.1f 0 1 1 %.1f %.1f",
        cx, cy - r, r, r, cx, cy + r, r, r, cx, cy - r)
end

local function arcPath(cx: number, cy: number, r: number, fraction: number): string
    if fraction >= 0.999 then return circlePath(cx, cy, r) end
    local angle = fraction * 2 * math.pi
    local large = if angle > math.pi then 1 else 0
    return string.format("M%.1f %.1f A%.1f %.1f 0 %d 1 %.2f %.2f",
        cx, cy - r, r, r, large, cx + r * math.sin(angle), cy - r * math.cos(angle))
end

local MINI_RING = circlePath(12, 12, 9.5)
local DIAL_RING = circlePath(50, 50, 43)
local BIG_RING = circlePath(100, 100, 91)
local BIG_DIAL_SIZE = 220

local function phaseAccent(phase: session.Phase): string
    if phase == "focus" then return FOCUS end
    if phase == "short" then return SHORT end
    return LONG
end

local function onAccent(phase: session.Phase): string
    return if phase == "focus" then TEXT else DARK_INK
end

local function phaseTitle(phase: session.Phase): string
    if phase == "focus" then return "Focus" end
    if phase == "short" then return "Short break" end
    return "Long break"
end

local function formatClock(ctx, timestamp: number): string
    local fmt = ctx.format and ctx.format.date
    if fmt then
        local formatted = fmt(timestamp, "jmm")
        if type(formatted) == "string" and formatted ~= "" then return formatted end
    end
    return tostring(os.date("%H:%M", math.floor(timestamp)))
end

return function(deps)
    local ui, omniwm = deps.ui, deps.omniwm
    local clock = deps.now or os.time
    local arm

    local function optionsOf(instance)
        if instance and instance.state.cadence == "deep" then return session.options(session.CADENCES.deep) end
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
        instance.state.cadence = if omniwm.store.get(CADENCE_KEY) == "deep" then "deep" else nil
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
            set(instance, session.judge(record, change(record, opts, now), opts, now))
        end
    end
    local toggle = act(session.toggle)
    local start = act(session.start)
    local skip = act(function(r, opts) return session.advance(r, opts) end)
    local skipToFocus = act(function(r, opts) return session.skipToFocus(r, opts) end)
    local reset = act(function(r, opts) return session.reset(r, opts) end)
    local addOne = act(function(r, opts, now) return session.extend(r, 60, opts, now) end)
    local addTwo = act(function(r, opts, now) return session.extend(r, 120, opts, now) end)
    -- Classic 25/5 <-> deep work 50/10. A running phase keeps its time; the next one uses the new cadence.
    local function switchCadence(next)
        local instance = next.instance
        local deep = instance.state.cadence ~= "deep"
        instance.state.cadence = if deep then "deep" else nil
        omniwm.store.set(CADENCE_KEY, if deep then "deep" else nil)
        local opts = optionsOf(instance)
        local record = session.tick(instance.state.record or session.new(opts), clock())
        if record.status == "idle" then
            local n = table.clone(record)
            n.extra = nil
            set(instance, session.load(n, opts))
        end
    end
    local addFive = act(function(r, opts, now) return session.extend(r, 300, opts, now) end)
    local phaseHandlers = {
        focus = act(function(r, opts) return session.setPhase(r, "focus", opts) end),
        short = act(function(r, opts) return session.setPhase(r, "short", opts) end),
        long = act(function(r, opts) return session.setPhase(r, "long", opts) end),
    }

    -- How strict the break screen is now, and the motivation tone (firm from the first strike).
    local function strictness(instance, record)
        local options = instance and instance.options or {}
        local level = discipline.level(record.strikes, discipline.mode(options.discipline))
        local tone = if level >= 1 then "firm" else motivation.tone(options.breakTone)
        return level, discipline.allows(level), tone
    end

    -- Back at the Mac (PRESENT_VAR is new): start focus when nothing runs. Time away counts as
    -- the break that was due if it was at least as long; a shorter absence leaves it waiting.
    local function presence(ctx)
        local instance = ctx and ctx.instance
        local vars = ctx and ctx.data and ctx.data.vars
        local raw = vars and vars[PRESENT_VAR]
        if not instance or type(raw) ~= "string" then return end
        local at, away = string.match(raw, "^([0-9]+):([0-9]+)$")
        at, away = tonumber(at), tonumber(away)
        if not at or not away then return end
        local state = instance.state
        if state.presentSeen == nil then state.presentSeen = tonumber(omniwm.store.get(PRESENT_KEY)) or 0 end
        if at <= state.presentSeen then return end
        state.presentSeen = at
        omniwm.store.set(PRESENT_KEY, at)
        local now = clock()
        if now - at > PRESENT_FRESH then return end
        local opts = optionsOf(instance)
        local record = session.tick(state.record or session.new(opts), now)
        local due = record.status == "idle" and record.phase ~= "focus"
            or (record.status == "done" and record.phase == "focus")
        if due then
            local nextBreak = if record.status == "done" then session.advance(record, opts) else record
            if away < session.remaining(nextBreak, opts, now) then return end
            record = session.skipToFocus(record, opts)
        end
        if record.status == "idle" and record.phase == "focus" or record.status == "done" and record.phase ~= "focus" then
            set(instance, session.start(record, opts, now))
        end
    end

    local function compact(ctx)
        presence(ctx)
        local record, now = current(ctx)
        local opts = optionsOf(ctx.instance)
        local accent = phaseAccent(record.phase)
        local left = session.remaining(record, opts, now)
        local mark
        if record.status == "running" or record.status == "paused" then
            local frac = session.fraction(record, opts, now)
            local paused = record.status == "paused"
            local ring = { key = "ring", w = 14, h = 14, center = true,
                ui.path{ key = "track", w = 14, h = 14, viewBox = { 0, 0, 24, 24 }, d = MINI_RING,
                    border = "#ffffff2e", borderWidth = 2.6, decorative = true } }
            if frac > 0.002 then
                ring[#ring + 1] = ui.path{ key = "arc", w = 14, h = 14, viewBox = { 0, 0, 24, 24 },
                    d = arcPath(12, 12, 9.5, frac), border = accent, borderWidth = 2.6,
                    opacity = if paused then 0.5 else 1, animate = "ease", decorative = true }
            end
            if paused then
                ring[#ring + 1] = ui.box{ key = "pausedDot", w = 4, h = 4, radius = 2, fill = PAUSED, decorative = true }
            end
            mark = ui.stack(ring)
        elseif record.status == "done" then
            mark = ui.symbol{ key = "mark", name = "checkmark.circle.fill", size = 12, weight = "semibold", color = accent }
        else
            mark = ui.symbol{ key = "mark",
                name = if record.phase == "focus" then "timer" else "cup.and.saucer.fill",
                size = 11, weight = "semibold", color = STRIP_IDLE }
        end
        local text = if record.status == "done" then "Done" else session.format(left)
        local textColor = if record.status == "idle" then STRIP_IDLE
            elseif record.status == "paused" then SECONDARY
            else TEXT
        return ui.row{ key = "compact", gap = 6, center = true,
            mark,
            ui.text{ key = "time", text = text, size = 12, weight = "semibold", style = "rounded",
                color = textColor, reserve = "00:00" } }
    end

    local function iconButton(key: string, symbol: string, help: string, onClick)
        return ui.stack{ key = key, w = 36, h = 36, radius = 18, cursor = "pointer", help = help,
            fill = SURFACE, hover = SURFACE_HOVER, pressScale = 0.92, pressAnimate = PRESS, onClick = onClick,
            ui.symbol{ name = symbol, size = 14, weight = "semibold", color = TEXT } }
    end

    local function nudgeButton(key: string, label: string, help: string, onClick)
        return ui.stack{ key = key, w = 44, h = 24, radius = 12, cursor = "pointer", help = help,
            fill = SURFACE, hover = SURFACE_HOVER, pressScale = 0.94, pressAnimate = PRESS, onClick = onClick,
            ui.text{ key = "label", text = label, size = 11, weight = "semibold", style = "rounded", color = SECONDARY } }
    end

    local function phaseBar(record)
        -- A segmented control as the macOS 27 UI Kit draws one on glass: the track white 12% + 5%,
        -- the selected segment solid in its accent with its ink, the others' labels in the text color.
        local seg = { key = "phases", pad = 3, gap = 2, radius = 14, fill = "#ffffff2a", center = true }
        for _, p in PHASES do
            local active = record.phase == p.id
            local accent = phaseAccent(p.id)
            seg[#seg + 1] = ui.stack{ key = "phase-" .. p.id, w = 52, h = 22, radius = 11,
                cursor = "pointer",
                fill = if active then accent else nil,
                hover = if active then nil else "#ffffff18",
                hoverOpacity = if active then 0.9 else nil,
                pressScale = 0.95, pressAnimate = PRESS,
                onClick = phaseHandlers[p.id],
                ui.text{ text = p.label, size = 11, weight = if active then "semibold" else "medium",
                    color = if active then onAccent(p.id) else "#fffffff5" } }
        end
        return ui.row(seg)
    end

    local function roundDots(record, opts)
        local dots = session.dots(record, opts)
        local size = if dots.total > 6 then 6 else 7
        local row = { key = "rounds", gap = if dots.total > 6 then 4 else 5, center = true }
        for i = 1, dots.total do
            if i <= dots.done then
                row[#row + 1] = ui.box{ key = "dot-" .. i, w = size, h = size, radius = size / 2,
                    fill = FOCUS, animate = "ease", decorative = true }
            elseif i == dots.active then
                local running = record.status == "running"
                local paused = record.status == "paused"
                row[#row + 1] = ui.box{ key = "dot-" .. i, w = size * 2, h = size, radius = size / 2,
                    fill = if running then FOCUS elseif paused then PAUSED else FOCUS .. "38",
                    border = if not running and not paused then FOCUS .. "b3" else nil,
                    borderWidth = if not running and not paused then 1 else nil,
                    animate = "ease", decorative = true }
            else
                row[#row + 1] = ui.box{ key = "dot-" .. i, w = size, h = size, radius = size / 2,
                    fill = "#ffffff24", animate = "ease", decorative = true }
            end
        end
        return ui.row(row)
    end

    local function dial(record, opts, now, accent: string, left: number)
        local running = record.status == "running"
        local paused = record.status == "paused"
        local done = record.status == "done"
        local idle = record.status == "idle"
        local drawFrac = if done or idle then 1 else session.fraction(record, opts, now)

        local stack = { key = "dial", w = DIAL_SIZE, h = DIAL_SIZE, center = true,
            ui.path{ key = "track", w = DIAL_SIZE, h = DIAL_SIZE, viewBox = { 0, 0, 100, 100 }, d = DIAL_RING,
                border = TRACK, borderWidth = 5.5, decorative = true } }
        if drawFrac > 0.002 then
            local arc = arcPath(50, 50, 43, drawFrac)
            stack[#stack + 1] = ui.path{ key = "arc", w = DIAL_SIZE, h = DIAL_SIZE, viewBox = { 0, 0, 100, 100 },
                d = arc, border = if idle then accent .. "73" else accent, borderWidth = 5.5,
                opacity = if paused then 0.55 else 1, animate = "ease", decorative = true }
        end

        if done then
            stack[#stack + 1] = ui.column{ key = "readout", gap = 2, center = true,
                ui.symbol{ key = "doneMark", name = "checkmark", size = 28, weight = "bold", color = accent },
                ui.text{ key = "time", text = "0:00", size = 12, weight = "medium", style = "rounded", color = MUTED } }
        else
            local big = left >= 6000
            local sub = if paused
                then ui.text{ key = "dialStatus", text = "PAUSED", size = 9, weight = "bold", color = PAUSED }
                else ui.symbol{ key = "dialIcon",
                    name = if record.phase == "focus" then "flame.fill" else "cup.and.saucer.fill",
                    size = 11, weight = "semibold", color = if running then accent else "#ffffff59" }
            stack[#stack + 1] = ui.column{ key = "readout", gap = 3, center = true,
                ui.box{ h = 4, decorative = true },
                ui.text{ key = "time", text = session.format(left), size = if big then 22 else 28,
                    weight = "semibold", style = "rounded",
                    color = if paused then "#ffffffcc" else TEXT },
                sub }
        end
        return ui.stack(stack)
    end

    local function subline(ctx, record, opts, accent: string)
        if record.status == "running" then
            return ui.row{ key = "subline", gap = 6, center = true,
                ui.box{ key = "liveDot", w = 6, h = 6, radius = 3, fill = accent, decorative = true },
                ui.text{ key = "endsAt", text = "Ends at " .. formatClock(ctx, record.deadline),
                    size = 12, weight = "medium", color = SECONDARY, lines = 1, maxWidth = RIGHT_W - 12 } }
        end
        if record.status == "paused" then
            return ui.row{ key = "subline", gap = 6, center = true,
                ui.box{ key = "pausedDot", w = 6, h = 6, radius = 3, fill = PAUSED, decorative = true },
                ui.text{ key = "status", text = "Paused", size = 12, weight = "medium",
                    color = PAUSED, lines = 1, maxWidth = RIGHT_W - 12 } }
        end
        if record.status == "done" then
            local nextPhase = session.advance(record, opts).phase
            return ui.row{ key = "subline", gap = 6, center = true,
                ui.box{ key = "nextDot", w = 6, h = 6, radius = 3, fill = phaseAccent(nextPhase), decorative = true },
                ui.text{ key = "status", text = "Up next: " .. phaseTitle(nextPhase),
                    size = 12, weight = "medium", color = SECONDARY, lines = 1, maxWidth = RIGHT_W - 12 } }
        end
        return ui.text{ key = "status",
            text = if record.phase == "focus" then "Ready to focus" else "Ready for a break",
            size = 12, color = MUTED, lines = 1, maxWidth = RIGHT_W }
    end

    local function expanded(ctx)
        presence(ctx)
        local record, now = current(ctx)
        local opts = optionsOf(ctx.instance)
        local accent = phaseAccent(record.phase)
        local left = session.remaining(record, opts, now)

        local controls = { key = "controls", w = RIGHT_W, gap = 8, center = true }
        if record.status == "done" then
            local nextPhase = session.advance(record, opts).phase
            local nextFill = phaseAccent(nextPhase)
            local nextInk = onAccent(nextPhase)
            controls[#controls + 1] = ui.stack{ key = "next", w = RIGHT_W - 44, h = 36, radius = 18,
                cursor = "pointer", fill = nextFill, hoverOpacity = 0.88,
                pressScale = 0.96, pressAnimate = PRESS, onClick = start,
                ui.row{ gap = 6, center = true,
                    ui.symbol{ name = "play.fill", size = 12, weight = "bold", color = nextInk },
                    ui.text{ text = session.nextLabel(record, opts), size = 13, weight = "semibold",
                        color = nextInk, lines = 1, maxWidth = RIGHT_W - 76 } } }
        else
            local running = record.status == "running"
            local paused = record.status == "paused"
            local primaryLabel = if running then "Pause" elseif paused then "Resume" else "Start"
            local primaryFill = if running then accent .. "38" else accent
            local primaryInk = if running then accent else onAccent(record.phase)
            controls[#controls + 1] = ui.stack{ key = "toggle", w = RIGHT_W - 88, h = 36, radius = 18,
                cursor = "pointer", help = primaryLabel,
                -- No outline: the kit's buttons on glass have none, the tint alone sets it apart.
                fill = primaryFill,
                hoverOpacity = 0.88, pressScale = 0.96, pressAnimate = PRESS, onClick = toggle,
                ui.row{ gap = 6, center = true,
                    ui.symbol{ name = if running then "pause.fill" else "play.fill",
                        size = 12, weight = "bold", color = primaryInk },
                    ui.text{ text = primaryLabel, size = 13, weight = "semibold",
                        color = primaryInk, lines = 1, maxWidth = RIGHT_W - 120 } } }
            local _, allows = strictness(ctx.instance, record)
            if record.phase == "focus" or allows.skip then
                controls[#controls + 1] = iconButton("skip", "forward.end.fill",
                    if record.phase == "focus" then "Skip to the break" else "Skip to focus", skip)
            end
        end
        controls[#controls + 1] = iconButton("reset", "arrow.counterclockwise", "Start over", reset)

        local rightCol = ui.column{ key = "right", w = RIGHT_W, gap = 10, center = false,
            ui.column{ key = "info", gap = 3, center = false,
                ui.text{ key = "label", text = session.label(record, opts), size = 15, weight = "semibold",
                    color = TEXT, lines = 1, maxWidth = RIGHT_W },
                subline(ctx, record, opts, accent) },
            ui.row{ key = "nudge", gap = 6, center = true,
                nudgeButton("add1", "+1m", "Add 1 minute", addOne),
                nudgeButton("add5", "+5m", "Add 5 minutes", addFive),
                ui.stack{ key = "cadence", w = 56, h = 24, radius = 12, cursor = "pointer",
                    help = if ctx.instance.state.cadence == "deep" then "Switch to classic 25/5" else "Switch to deep work 50/10",
                    fill = if ctx.instance.state.cadence == "deep" then FOCUS .. "2e" else SURFACE,
                    hover = SURFACE_HOVER, pressScale = 0.94, pressAnimate = PRESS, onClick = switchCadence,
                    ui.text{ key = "label", text = string.format("%d/%d", opts.focus, opts.shortBreak),
                        size = 11, weight = "semibold", style = "rounded",
                        color = if ctx.instance.state.cadence == "deep" then FOCUS else SECONDARY } } },
            ui.row(controls) }

        local rows = { key = "pomodoro", w = PANEL_INNER_W, gap = 14, center = true,
            ui.row{ key = "header", w = PANEL_INNER_W, center = true,
                phaseBar(record),
                ui.box{ key = "spacer", grow = 1, h = 1, decorative = true },
                roundDots(record, opts) },
            ui.row{ key = "body", w = PANEL_INNER_W, gap = 18, center = true,
                dial(record, opts, now, accent, left),
                rightCol } }
        local err = ctx.instance.state.saveError
        if err then
            rows[#rows + 1] = ui.text{ key = "error", text = "Not saved: " .. err, size = 11,
                color = "#ff453a", maxWidth = PANEL_INNER_W }
        end
        return ui.column(rows)
    end

    -- `props` with the children given that are not nil (a button the strictness level took away).
    local function with(props, ...)
        for i = 1, select("#", ...) do
            local child = select(i, ...)
            if child then props[#props + 1] = child end
        end
        return props
    end

    local function takeoverPill(key: string, w: number, h: number, label: string, symbol: string?, onClick, fill: string?, color: string?, border: string?)
        local inner = { gap = 8, center = true }
        local ink = color or TEXT
        local isAccent = fill ~= nil and string.sub(fill, 1, 7) ~= "#ffffff"
        if symbol then
            inner[#inner + 1] = ui.symbol{ name = symbol, size = if h >= 48 then 15 else 13, weight = "semibold", color = ink }
        end
        inner[#inner + 1] = ui.text{ text = label, size = if h >= 48 then 16 else 14, weight = "semibold", color = ink }
        return ui.stack{ key = key, w = w, h = h, radius = h / 2, cursor = "pointer",
            fill = fill or "#ffffff1c",
            border = border, borderWidth = if border then 0.5 else nil,
            hover = if isAccent then nil else "#ffffff30",
            hoverOpacity = if isAccent then 0.88 else nil,
            pressScale = 0.96, pressAnimate = PRESS, onClick = onClick,
            ui.row(inner) }
    end

    -- Borderless macOS Lock Screen break overlay (Signpost's takeover layer provides the
    -- edge-to-edge full-screen blur & scrim across every display):
    -- prompts to start a break (or postpone +2m/+5m) when focus ends, counts down during breaks,
    -- and offers a clean "Start focus" transition once a break ends.
    local function overlay(ctx)
        local record, now = current(ctx)
        local opts = optionsOf(ctx.instance)
        local left = session.remaining(record, opts, now)

        if record.phase == "focus" and record.status == "done" then
            local nextRec = session.advance(record, opts)
            local isLong = nextRec.phase == "long"
            local nextColor = phaseAccent(nextRec.phase)
            local nextInk = onAccent(nextRec.phase)
            local nextMin = math.ceil(session.remaining(nextRec, opts, now) / 60)
            local _, allows = strictness(ctx.instance, record)
            local note = discipline.note(record.strikes, record.owed)
            local doneInCycle = if isLong then opts.rounds else (record.round % opts.rounds)
            local roundNote = if isLong
                then string.format("All %d rounds complete", opts.rounds)
                else string.format("Round %d of %d complete", doneInCycle, opts.rounds)
            return ui.column(with({ key = "takeover-card", gap = 26, center = true },
                ui.column{ key = "takeover-header", gap = 10, center = true,
                    roundDots(record, opts),
                    ui.text{ key = "takeover-badge", text = roundNote, size = 13, weight = "medium", color = SECONDARY } },
                ui.column{ key = "takeover-copy", gap = 10, center = true,
                    ui.symbol{ key = "takeover-hero",
                        name = if isLong then "leaf.fill" else "cup.and.saucer.fill",
                        size = 42, weight = "regular", color = nextColor },
                    ui.box{ h = 2, decorative = true },
                    ui.text{ key = "takeover-title",
                        text = if isLong then "Time for a long break" else "Time for a break",
                        size = 44, weight = "bold", style = "rounded", color = TEXT },
                    ui.text{ key = "takeover-subtitle",
                        text = string.format("Step away from the screen for %d minutes.", nextMin),
                        size = 17, weight = "regular", color = SECONDARY } },
                ui.column(with({ key = "takeover-actions", gap = 14, center = true },
                    takeoverPill("takeover-start", 248, 50,
                        string.format("Start %dm %s", nextMin, if isLong then "long break" else "break"),
                        "play.fill", start, nextColor, nextInk),
                    if allows.postpone2 then ui.row(with({ key = "takeover-postpone-row", gap = 12, center = true },
                        takeoverPill("takeover-postpone-2", 118, 40, "+2 min", "clock.arrow.circlepath",
                            addTwo, "#ffffff1c", TEXT, "#ffffff2b"),
                        if allows.postpone5 then takeoverPill("takeover-postpone-5", 118, 40, "+5 min", "clock.arrow.circlepath",
                            addFive, "#ffffff1c", TEXT, "#ffffff2b") else nil)) else nil)),
                if note then ui.text{ key = "takeover-strikes", text = note, size = 13, weight = "medium", color = PAUSED } else nil,
                if allows.skip then ui.stack{ key = "takeover-skip", w = 124, h = 34, radius = 17, cursor = "pointer",
                    hover = "#ffffff16", pressScale = 0.96, pressAnimate = PRESS, onClick = skipToFocus,
                    ui.text{ text = "Skip break", size = 13, weight = "medium", color = "#ffffff80" } } else nil))
        end

        if (record.phase == "short" or record.phase == "long") and (record.status == "running" or record.status == "paused") then
            local accent = phaseAccent(record.phase)
            local isLong = record.phase == "long"
            local paused = record.status == "paused"
            local frac = session.fraction(record, opts, now)
            local _, allows, tone = strictness(ctx.instance, record)
            local note = discipline.note(record.strikes, record.owed)
            local bigDial = { key = "takeover-dial", w = BIG_DIAL_SIZE, h = BIG_DIAL_SIZE,
                ui.path{ key = "takeover-track", w = BIG_DIAL_SIZE, h = BIG_DIAL_SIZE, viewBox = { 0, 0, 200, 200 },
                    d = BIG_RING, border = "#ffffff1c", borderWidth = 5, decorative = true } }
            if frac > 0.002 then
                bigDial[#bigDial + 1] = ui.path{ key = "takeover-arc", w = BIG_DIAL_SIZE, h = BIG_DIAL_SIZE,
                    viewBox = { 0, 0, 200, 200 }, d = arcPath(100, 100, 91, frac), border = accent, borderWidth = 5,
                    opacity = if paused then 0.5 else 1, animate = "ease", decorative = true }
            end
            local bigTime = left >= 6000
            bigDial[#bigDial + 1] = ui.column{ key = "takeover-readout", gap = 6, center = true,
                ui.box{ h = 6, decorative = true },
                ui.text{ key = "takeover-time", text = session.format(left), size = if bigTime then 46 else 56,
                    weight = "semibold", style = "rounded", color = if paused then "#ffffffcc" else TEXT },
                if paused
                    then ui.text{ key = "takeover-status", text = "Paused", size = 13, weight = "semibold", color = PAUSED }
                    else ui.text{ key = "takeover-endsAt", text = "Ends at " .. formatClock(ctx, record.deadline),
                        size = 13, weight = "medium", color = SECONDARY } }
            return ui.column(with({ key = "takeover-card", gap = 26, center = true },
                ui.column{ key = "takeover-header", gap = 10, center = true,
                    ui.text{ key = "takeover-badge", text = if isLong then "Long break" else "Short break",
                        size = 15, weight = "semibold", color = accent },
                    roundDots(record, opts) },
                ui.stack(bigDial),
                ui.text{ key = "takeover-subtitle",
                    text = motivation.pick(tone, record.phase, record.serial or 0, now),
                    size = 17, weight = "regular", color = SECONDARY },
                if note then ui.text{ key = "takeover-strikes", text = note, size = 13, weight = "medium", color = PAUSED } else nil,
                ui.row(with({ key = "takeover-controls", gap = 12, center = true },
                    -- A paused break can always resume, even when Pause is no longer offered.
                    if allows.pause or paused then takeoverPill("takeover-toggle", 132, 42,
                        if paused then "Resume" else "Pause",
                        if paused then "play.fill" else "pause.fill",
                        toggle, "#ffffff1c", TEXT, "#ffffff2b") else nil,
                    takeoverPill("takeover-add-2", 104, 42, "+2 min", "plus",
                        addTwo, "#ffffff16", TEXT, "#ffffff24"))),
                if allows.endEarly then ui.stack{ key = "takeover-skip", w = 152, h = 34, radius = 17, cursor = "pointer",
                    hover = "#ffffff16", pressScale = 0.96, pressAnimate = PRESS, onClick = skipToFocus,
                    ui.text{ text = "End break early", size = 13, weight = "medium", color = "#ffffff80" } } else nil))
        end

        local nextRound = if record.phase == "long" then 1 else (record.round % opts.rounds + 1)
        return ui.column{ key = "takeover-card", gap = 26, center = true,
            roundDots(record, opts),
            ui.column{ key = "takeover-copy", gap = 10, center = true,
                ui.symbol{ key = "takeover-hero", name = "flame.fill", size = 42, weight = "regular", color = FOCUS },
                ui.box{ h = 2, decorative = true },
                ui.text{ key = "takeover-title", text = "Break over",
                    size = 44, weight = "bold", style = "rounded", color = TEXT },
                ui.text{ key = "takeover-subtitle",
                    text = string.format("Ready for focus round %d of %d?", nextRound, opts.rounds),
                    size = 17, weight = "regular", color = SECONDARY } },
            takeoverPill("takeover-start", 224, 50, "Start focus", "play.fill", start, FOCUS, TEXT),
            ui.stack{ key = "takeover-skip", w = 116, h = 34, radius = 17, cursor = "pointer",
                hover = "#ffffff16", pressScale = 0.96, pressAnimate = PRESS, onClick = skipToFocus,
                ui.text{ text = "Not yet", size = 13, weight = "medium", color = "#ffffff80" } } }
    end

    return {
        init = init,
        deinit = cancel,
        activity = function(ctx)
            presence(ctx)
            local record = ctx.instance.state.record
            if not record then return { priority = 0 } end
            local now = clock()
            return session.activity(session.tick(record, now), optionsOf(ctx.instance), now)
        end,
        views = { compact = compact, expanded = expanded, overlay = overlay },
    }
end
