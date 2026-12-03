-- Signpost's setup, built around an `omniwm` API so tests can pass a fake one
-- (tests/setup.test.luau). setup.luau passes the real one; see it for the options.

local notices = require("./notice")
local cheatsheet = require("./cheatsheet")
local optionsModule = require("./options")

local core = {}

local WIDGET = "signpost"
local READS = { "windows", "details", "columns", "frames", "monitors", "rules", "workspaces" }
local LOOKS = { "pill", "glass", "banner", "chip", "hud" }
local CHUNKS_KEY = "signpost.sheetChunks" -- how many signpost.sheet.<n> vars the last publish set

function core.make(wm: any): (options: any?) -> ()
    local done = false

    local function show(e: any, id: string?, own: boolean?)
        local notice = notices.noticeFor(e, id, own)
        if notice then
            wm.dispatch("shell", "trigger", WIDGET, "show", notice)
        end
    end

    -- Unset vars a bigger payload (or a sheet now switched off) left behind. omniwm.store
    -- remembers the count across reloads; it can only be used inside a callback.
    local function forget(count: number)
        local previous = wm.store.get(CHUNKS_KEY)
        for _, name in cheatsheet.staleVars(count, if type(previous) == "number" then previous else nil) do
            wm.dispatch("shell", "unset", name)
        end
        if count == 0 then
            wm.dispatch("shell", "unset", "signpost.sheet.count")
            wm.dispatch("shell", "unset", "signpost.sheet.version")
        end
        wm.store.set(CHUNKS_KEY, count)
    end

    local function publish(settings: any, extra: any)
        local payload: string = cheatsheet.payload(settings, extra)
        local chunks: { string } = cheatsheet.chunks(payload, 4000)
        for i, chunk in chunks do
            wm.dispatch("shell", "set", "signpost.sheet." .. i, chunk)
        end
        wm.dispatch("shell", "set", "signpost.sheet.count", tostring(#chunks))
        wm.dispatch("shell", "set", "signpost.sheet.version", cheatsheet.version(payload))
        forget(#chunks)
    end

    return function(raw: any?)
        if done then
            wm.log("signpost: setup() already ran; call it once in init.luau")
            return
        end
        done = true

        local opts, problems = optionsModule.normalize(raw)
        for _, p in problems do
            wm.log("signpost: " .. p)
        end
        local settings: any = opts.settings
        if not settings then
            -- Inside a Luau function: require resolves "../" from the file that calls it.
            local ok, loaded = pcall(function()
                return require("../settings")
            end)
            if ok and type(loaded) == "table" then
                settings = loaded
            else
                wm.log("signpost: no settings.luau next to signpost/; pass settings = require(\"./settings\")")
                settings = {}
            end
        end
        local general = type(settings.general) == "table" and settings.general or {}
        local hyper: string = opts.hyper
            or (if type(general.hyperKeyModifiers) == "string" then general.hyperKeyModifiers else nil)
            or "Control+Option+Command"

        if opts.notices then
            -- Your own toggle gets a notice without "you toggled it" (or none, with
            -- noticeOwnToggles = false). The last override seen per window tells a toggle back
            -- (override cleared) from a rule's change.
            local overrides: { [string]: string } = {}
            wm.on("window.update_state", function(e: any)
                local now = notices.manualOverride(e, e.id)
                local previous = overrides[e.id]
                overrides[e.id] = now
                local own = notices.ownToggle(previous, now)
                if own and not opts.noticeOwnToggles then return end
                show(e, e.id, own)
            end, { reads = READS })
            wm.on("window.close", function(e: any)
                if e.id then overrides[e.id] = nil end
            end)
        end

        -- A new window on a workspace no display shows: say where it went. Quiet for the first
        -- seconds after loading, when OmniWM admits every open window.
        if opts.notices and opts.noticeOpenedElsewhere then
            local started = false
            wm.timer({ afterSeconds = 5 }, function()
                started = true
            end)
            wm.on("window.open", function(e: any)
                if not started then return end
                local notice = notices.openedElsewhere(e, settings)
                if notice then
                    wm.dispatch("shell", "trigger", WIDGET, "show", notice)
                end
            end, { reads = READS })
            for _, look in LOOKS do
                wm.command("Signpost Look: " .. look:sub(1, 1):upper() .. look:sub(2), function(ctx: any)
                    wm.dispatch("shell", "trigger", WIDGET, "look", look)
                    show(ctx, ctx.windowId)
                end, { reads = READS })
            end
        end

        local actions: { [string]: (ctx: any) -> () } = {}
        if opts.notices then
            actions["signpost.windowState"] = function(ctx: any)
                show(ctx, ctx.windowId)
            end
        end
        if opts.cheatSheet then
            -- The focused display goes along, so the sheet opens there even without a workspace bar.
            actions["signpost.cheatSheet"] = function(ctx: any)
                local display: string? = notices.currentDisplay(ctx)
                wm.dispatch("shell", "trigger", WIDGET, "sheet", if display then "toggle " .. display else "toggle")
            end
        end

        -- A key settings.luau already uses stays with settings.luau: Signpost skips it and says so.
        local listed = {}
        local sheetHotkey: string? = nil
        for _, k in cheatsheet.signpostKeys(opts.keys) do
            local action = actions[k.id]
            if not action then continue end
            local taken = cheatsheet.clash(settings, hyper, k.binding)
            if taken then
                wm.log("signpost: " .. k.binding .. " is already " .. taken .. " in settings.luau; "
                    .. "pick another key with setup{ keys = { ... } }")
                continue
            end
            wm.keymap.set(cheatsheet.chord(hyper, k.key), action, { reads = READS })
            if k.id == "signpost.cheatSheet" then
                sheetHotkey = k.binding
            else
                table.insert(listed, { id = k.id, binding = k.binding })
            end
        end

        -- The keyboard mode goes to the widget for the mode-aware sheet.
        if opts.cheatSheet and opts.sheetFollowsMode then
            -- The focused display goes along for displays without a bar (they can't tell focus).
            wm.on("keybinds.submap", function(e: any)
                local name = string.gsub(tostring(e.name or "normal"), "%s+", "-")
                local display: string? = notices.currentDisplay(e)
                wm.dispatch("shell", "trigger", WIDGET, "mode", if display then name .. " " .. display else name)
            end, { reads = READS })
        end

        if not opts.cheatSheet then
            wm.timer({ afterSeconds = 1 }, function()
                wm.dispatch("shell", "unset", "signpost.chip") -- from 0.3.0's pause chip
                forget(0)
            end)
            return
        end

        -- settings.luau as JSON in shell vars signpost.sheet.<n> (a var holds at most 4096
        -- bytes), then count and version; the widget reads them only when the hash matches.
        local extra: { [string]: any } = {
            hotkeys = listed,
            sheetHotkey = sheetHotkey,
            prefs = {
                hide = opts.hide,
                labels = opts.labels,
                showWorkspaces = opts.showWorkspaces,
                showFloating = opts.showFloating,
                followMode = opts.sheetFollowsMode,
                followLayout = opts.sheetFollowsLayout,
                runActions = opts.sheetRunsActions,
            },
        }
        -- Spotlight says which of the rules' apps are installed; the rest stay off the sheet.
        -- If it can't tell (no answer, Spotlight off), the sheet shows every app.
        wm.timer({ afterSeconds = 1 }, function()
            wm.dispatch("shell", "unset", "signpost.chip") -- from 0.3.0's pause chip
            local query = cheatsheet.spotlightQuery(cheatsheet.appIds(settings))
            if not query then
                publish(settings, extra)
                return
            end
            wm.launch({ "/usr/bin/mdfind", "-attr", "kMDItemCFBundleIdentifier", query }, function(result: any)
                if result.status == "exited" and result.code == 0 and not result.stdoutTruncated then
                    extra.installed = cheatsheet.installedFrom(result.stdout)
                else
                    wm.log("signpost: couldn't ask Spotlight for installed apps (" .. tostring(result.status) .. ")")
                end
                publish(settings, extra)
            end)
        end)
    end
end

return core
