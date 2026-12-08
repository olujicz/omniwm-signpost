--!nonstrict
-- The cheat sheet's state and layer (Hyper+/, bound by setup.luau): the `sheet` trigger, the
-- model from the published payload (sheet/data.luau), and the panel (sheet/view.luau). Click a
-- row, or type and press Return, to run it.
-- `deps` = { ui, omniwm, json }: OmniShell's globals in init.luau, fakes in tests.
-- `hooks.escape(ctx)`, when given, takes Escape first and says whether it did (an alert over the
-- sheet, alertlayer.escape).

local message = require("./message")
local context = require("./context")
local mode = require("./mode")
local search = require("./sheet/search")
local view = require("./sheet/view")
local sheetData = require("./sheet/data")
local run = require("./sheet/run")
local updates = require("./updates")

return function(deps, hooks)
    local ui, omniwm, json = deps.ui, deps.omniwm, deps.json
    hooks = hooks or {}
    local sheet = {}

    function sheet.close(ctx)
        local state = ctx.state
        state.sheet = false
        state.query = ""
    end

    -- Only the focused display's instance opens; every other display closes its sheet.
    function sheet.command(ctx, value: string?)
        local action, display = message.sheetCommand(value)
        local island = ctx.data.island
        -- A hidden island (fullscreen app) doesn't open: the sheet would pop up later, unasked.
        local here = island ~= nil and island.visible ~= false and context.isTarget(ctx, message, display)
        local open = if action == "close" then false
            elseif action == "open" then here
            else here and not ctx.state.sheet
        if open then
            ctx.state.sheet = true
            ctx.state.query = ""
        else
            sheet.close(ctx)
        end
    end

    -- The model is rebuilt only when the payload or the query changes.
    local function sheetModel(ctx)
        local state = ctx.state
        -- Reassemble (and hash ~7 KB) only when the version stamp changes: render has an 8 ms budget.
        -- Nil while a set is incomplete or mid-publish: keep the last good model then.
        local vars = ctx.data.vars or {}
        -- A set that didn't assemble (a chunk missing or never sent) is remembered by its cheap key,
        -- so it isn't joined and hashed again on every render until something changes.
        local stamp = vars["signpost.sheet.version"]
        local raw = nil
        if stamp ~= state.stamp then
            local key = sheetData.key(vars)
            if key ~= state.badKey then
                raw = sheetData.assemble(vars)
                state.badKey = if raw then nil else key
            end
        end
        if raw and state.rawKey ~= raw then
            state.stamp = stamp
            -- json.decode returns nil and the reason for bad JSON; pcall covers a decoder that throws.
            local ok, data, err = pcall(json.decode, raw)
            if ok and type(data) == "table" then
                state.rawKey = raw
                local prefs = if type(data.prefs) == "table" then data.prefs else {}
                state.base = search.make(data, prefs)
                state.followMode = prefs.followMode ~= false
                state.followLayout = prefs.followLayout ~= false
                state.runs = prefs.runActions ~= false
                state.filterKey = nil
            else
                omniwm.log("signpost: cheat-sheet data: " .. tostring(if ok then err or "not a JSON object" else data))
            end
        end
        if not state.base then
            state.base = search.make({}, {})
            state.filterKey = nil
        end
        local query = state.query or ""
        if state.filterKey ~= query then
            state.filterKey = query
            state.filtered = search.filter(state.base, query)
        end
        return state.filtered
    end

    -- What the sheet shows for `base` (sheetModel): the model for the focused layout, the
    -- command and row Return runs for the query (run.first gives nothing for a query with
    -- nothing to search for, such as spaces or "+"), the focused group, the layout, and whether
    -- rows run.
    local function shown(ctx, base)
        local state = ctx.state
        local query = state.query or ""
        local focus = mode.focusGroup(context.currentMode(ctx), state.followMode ~= false)
        local layout = if state.followLayout ~= false then context.focusedLayout(ctx) else nil
        local runs = state.runs ~= false
        local model = base
        if layout then
            local m = table.clone(base)
            m.groups = search.forLayout(base.groups, layout)
            model = m
        end
        local returnCommand, returnID = nil, nil
        if runs and query ~= "" then
            returnCommand, returnID = run.first(model.groups, model.workspaces, focus, query)
        end
        return model, returnCommand, returnID, focus, layout, runs
    end

    -- Close the sheet, then run the command: the action goes to the window that had focus before.
    local function runCommand(ctx, command: string)
        sheet.close(ctx)
        omniwm.run(command)
    end

    -- Esc clears a non-empty query, else closes; an alert over the sheet takes it first.
    local function escape(ctx)
        if hooks.escape and hooks.escape(ctx) then return end
        local state = ctx.state
        if (state.query or "") ~= "" then
            state.query = ""
            state.inputSeq = (state.inputSeq or 0) + 1 -- a fresh field, so the text really clears
        else
            sheet.close(ctx)
        end
    end

    local SHEET_ENV = {
        onChange = function(ctx, e)
            local text = e.text or ""
            -- The field is multiline (no focus ring); Return must not add a line. Strip it and
            -- remount the field with the clean text, since the shell won't change a field being edited.
            if string.find(text, "[\r\n]") then
                text = string.gsub(text, "[\r\n]", "")
                ctx.state.inputSeq = (ctx.state.inputSeq or 0) + 1
                -- Return runs the marked row (the first match) once something is typed: worked out
                -- for the query now, as a fast Return can come before the render that marks it.
                local command = nil
                if text ~= "" and text == (ctx.state.query or "") then
                    command = select(2, shown(ctx, sheetModel(ctx)))
                end
                if command then
                    runCommand(ctx, command)
                    return
                end
            end
            ctx.state.query = text
        end,
        onCancel = function(ctx) escape(ctx) end,
        onKey = function(ctx, e)
            if e.key == "escape" then escape(ctx) end
        end,
        -- A press outside closes the sheet, unless another element of the island takes it (a
        -- notice drawn over the sheet, an alert's button): that element's own click then runs.
        onOutside = function(ctx, e)
            if e and e.claimed then return end
            sheet.close(ctx)
        end,
        onRun = function(ctx, command: string) runCommand(ctx, command) end,
    }

    -- The sheet tree is rebuilt only when what it shows changes (model, query, size, field), not on
    -- every render while it is open: a big config is ~1000 nodes and render has an 8 ms budget.
    -- The handlers are module-level, so a cached tree never holds stale ones.
    -- `tag`: the update check's header tag (updates.tag), or nil.
    function sheet.render(ctx, w: number, h: number, C, tag: any?)
        local state = ctx.state
        local tagKey = if tag then tag.text .. "\n" .. tag.help else ""
        local base = sheetModel(ctx)
        local query = state.query or ""
        local inputKey = "q" .. (state.inputSeq or 0)
        local focus = mode.focusGroup(context.currentMode(ctx), state.followMode ~= false)
        local layout = if state.followLayout ~= false then context.focusedLayout(ctx) else nil
        local runs = state.runs ~= false
        local c = state.viewCache
        if c and c.model == base and c.query == query and c.w == w and c.h == h and c.inputKey == inputKey
            and c.focus == focus and c.layout == layout and c.runs == runs and c.colors == C and c.tag == tagKey then
            return c.tree
        end
        -- With a query, Return runs the first runnable match; the sheet marks it.
        local model, returnCommand, returnID = shown(ctx, base)
        state.returnCommand = returnCommand -- what the sheet marks (Return works it out afresh)
        local tree = view.render(model, {
            w = w, h = h, query = query, inputKey = inputKey, focus = focus, layout = layout, tag = tag,
            onTag = if tag and tag.command then function() updates.invoke(omniwm, tag.command) end else nil,
            runs = runs, returnID = returnID, returnCommand = returnCommand, colors = C, ui = ui,
            onChange = SHEET_ENV.onChange, onCancel = SHEET_ENV.onCancel,
            onKey = SHEET_ENV.onKey, onOutside = SHEET_ENV.onOutside, onRun = SHEET_ENV.onRun,
        })
        state.viewCache = { model = base, query = query, w = w, h = h, inputKey = inputKey, focus = focus,
            layout = layout, runs = runs, colors = C, tag = tagKey, tree = tree }
        return tree
    end

    return sheet
end
