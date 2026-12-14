-- Signpost's setup, built around an `omniwm` API so tests can pass a fake one
-- (tests/setup.test.luau). setup.luau passes the real one; see it for the options.

local notices = require("./notice")
local cheatsheet = require("./cheatsheet")
local optionsModule = require("./options")
local bring = require("./bring")
local VERSION = require("./version")
local updatecheck = require("./updatecheck")

local core = {}

local WIDGET = "signpost"
local READS = { "windows", "details", "columns", "frames", "monitors", "rules", "workspaces" }
-- What window.open needs (notices.openedElsewhere): the window and workspace
-- rows, and the monitors for the display you're on. "details" is required: without it a
-- workspace row has no `visible` or `displayName`, and every new window looked out of sight.
core.OPEN_READS = { "windows", "workspaces", "monitors", "details" }
-- The notice looks, one palette command each. The widget (message.luau) keeps its own copy;
-- tests/message.test.luau checks they match.
core.LOOKS = { "pill", "glass", "banner", "hud" }

-- A position as the widget reads it (placement.luau): "<align> <x> <y>", the nudge in whole
-- points (an integer prints without a decimal point the locale could turn into a comma).
function core.positionVar(p: { at: string, x: number, y: number }): string
    return p.at .. " " .. tostring(math.floor(p.x + 0.5)) .. " " .. tostring(math.floor(p.y + 0.5))
end
local CHUNKS_KEY = "signpost.sheetChunks" -- how many signpost.sheet.<n> vars the last publish set
-- Meeting mode's saved meeting and chip, removed after 0.1.0: cleared once at start.
local MEETING_KEY = "signpost.meeting"
local ELSEWHERE_KEY = "signpost.lastElsewhere" -- the bring key's window, kept across reloads
-- macOS's Liquid Glass setting (System Settings › Appearance, Clear … Tinted) as `defaults` keeps it.
local GLASS_READ = { "/usr/bin/defaults", "read", "-g", "NSGlassTintAmount" }
local SETTINGS_APP = "com.apple.systempreferences"
-- "Signpost: Update" runs signpost-update in the background. It detaches itself: installing
-- reloads this config, which stops the programs it started.
core.UPDATE_COMMAND = "Signpost: Update"
core.UPDATE_ARGV = updatecheck.argv("--background")

-- The shell var value for the macOS glass setting from a `defaults read` result: the amount
-- (0 Clear … 1 Tinted), "0" when the key isn't there (never changed: Clear), nil when unreadable.
function core.glassTint(result: any): string?
    if result.status ~= "exited" then return nil end
    if result.code ~= 0 then return "0" end
    local n = tonumber((string.gsub(result.stdout or "", "[ \t\r\n]+", "")))
    if n == nil or n ~= n then return nil end
    return tostring(math.clamp(n, 0, 1))
end

function core.make(wm: any): (options: any?) -> ()
    local done = false

    local sheetMayBeOpen = false -- the sheet key was pressed since the last close sent

    local function run(dispatches: { { string } })
        for _, d in dispatches do
            wm.dispatch(table.unpack(d))
        end
    end

    local function say(title: string, text: string?, e: any)
        local t: { [string]: string | number } = { title = title, symbol = "info.circle", accent = "gray", seconds = 1.6 }
        if text then t.text = text end
        local display = notices.currentDisplay(e)
        if display then t.display = display end
        wm.dispatch("shell", "trigger", WIDGET, "show", notices.encode(t))
    end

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
        -- Hyper in settings.luau, and Signpost's own (setup{ hyper = … } can make it another).
        local settingsHyper: string = cheatsheet.settingsHyper(settings)
        local hyper: string = opts.hyper or settingsHyper

        -- Signpost's own keys: a key settings.luau already uses stays with settings.luau, and
        -- Signpost skips it and says so. Worked out first, so notices can name the bring key.
        local wanted: { [string]: boolean } = {
            ["signpost.windowState"] = opts.notices, ["signpost.cheatSheet"] = opts.cheatSheet,
            ["signpost.bring"] = opts.bringHere,
        }
        -- Two Signpost keys on one chord: the first in signpostKeys order keeps it.
        local free: { [string]: any } = {}
        local claimed: { [string]: string } = {}
        for _, k in cheatsheet.signpostKeys(opts.keys) do
            if not wanted[k.id] then continue end
            local taken = cheatsheet.clash(settings, hyper, k.binding, settingsHyper)
            local chord = cheatsheet.normalBinding(k.binding, hyper)
            if taken then
                wm.log("signpost: " .. k.binding .. " is already " .. taken .. " in settings.luau; "
                    .. "pick another key with setup{ keys = { ... } }")
            elseif claimed[chord] then
                wm.log("signpost: " .. k.binding .. " is already " .. claimed[chord] .. "; "
                    .. k.id .. " gets no key, pick another with setup{ keys = { ... } }")
            else
                claimed[chord] = k.id
                free[k.id] = k
            end
        end
        -- A key as the sheet and notices name it (spelled out when Signpost's Hyper isn't settings.luau's).
        local function shown(binding: string): string
            return cheatsheet.shownBinding(binding, hyper, settingsHyper)
        end
        local bringKey = free["signpost.bring"]
        local bringBinding: string? = if opts.bringHere and bringKey then shown(bringKey.binding) else nil

        -- The last override seen per window tells your own float/tile toggle (override set or
        -- cleared) from a rule's change. After a reload nothing has been seen yet, so every event
        -- notes the other windows' overrides as they stand (`known`): only the first window to
        -- change after a reload can't be told apart.
        local overrides: { [string]: string } = {}
        local known: { [string]: boolean } = {}
        local function learn(e: any)
            for _, row in e.windows or {} do
                if type(row.id) == "string" and not known[row.id] and row.id ~= e.id then
                    known[row.id] = true
                    overrides[row.id] = row.manualOverride
                end
            end
            if e.id then known[e.id] = true end
        end
        if opts.notices then
            -- Your own toggle gets a notice without "you toggled it" (or none, with
            -- noticeOwnToggles = false).
            wm.on("window.update_state", function(e: any)
                learn(e)
                local now = notices.manualOverride(e, e.id)
                local previous = overrides[e.id]
                overrides[e.id] = now
                local own = notices.ownToggle(previous, now)
                if own and not opts.noticeOwnToggles then return end
                show(e, e.id, own)
            end, { reads = READS })
        end
        wm.on("window.close", function(e: any)
            if not e.id then return end
            overrides[e.id] = nil
            known[e.id] = nil
            if opts.bringHere and wm.store.get(ELSEWHERE_KEY) == e.id then wm.store.set(ELSEWHERE_KEY, nil) end
        end)

        -- A new window on a workspace no display shows: say where it went, and remember it for
        -- the bring key. Quiet for the first seconds after loading, when OmniWM admits every
        -- open window.
        local tellElsewhere = opts.notices and opts.noticeOpenedElsewhere
        if tellElsewhere or opts.bringHere then
            local started = false
            wm.timer({ afterSeconds = 5 }, function()
                started = true
            end)
            wm.on("window.open", function(e: any)
                if not started then return end
                local notice = notices.openedElsewhere(e, settings, bringBinding)
                if not notice then return end
                if opts.bringHere then wm.store.set(ELSEWHERE_KEY, e.id) end
                if tellElsewhere then
                    wm.dispatch("shell", "trigger", WIDGET, "show", notice)
                end
            end, { reads = core.OPEN_READS })
        end
        if opts.notices then
            for _, look in core.LOOKS do
                wm.command("Signpost Look: " .. (string.gsub(look, "^[a-z]", string.upper)), function(ctx: any)
                    wm.dispatch("shell", "trigger", WIDGET, "look", look)
                    show(ctx, ctx.windowId)
                end, { reads = READS })
            end
        end

        -- The style switch, kept by the widget across restarts (a `style` option wins at reload).
        for _, style in optionsModule.STYLES do
            wm.command("Signpost Style: " .. (string.gsub(style, "^[a-z]", string.upper)), function()
                wm.dispatch("shell", "trigger", WIDGET, "style", style)
            end)
        end

        -- Once a day: is a newer version out? (signpost-update --check; updatecheck.luau)
        if opts.updateCheck then
            updatecheck.start(wm, VERSION)
        else
            wm.timer({ afterSeconds = 1 }, function() updatecheck.off(wm) end)
        end

        -- The update, from the palette or a click on the widget's update notice (fromWidgets).
        -- signpost-update shows its own notices; only a launch that fails is told here. A second
        -- request while the first is still starting is dropped (a double click on the notice).
        local updating = false
        wm.command(core.UPDATE_COMMAND, function()
            if updating then
                wm.log("signpost: signpost-update is already starting; not launching it twice")
                return
            end
            updating = true
            local ok, err = pcall(wm.launch, core.UPDATE_ARGV, function(result: any)
                updating = false
                if result.status ~= "exited" or result.code ~= 0 then
                    wm.log("signpost: couldn't start signpost-update: " .. tostring(result.error or result.code))
                    wm.dispatch("shell", "trigger", WIDGET, "show", notices.encode({
                        title = "Can't update Signpost", text = "signpost-update didn't start; run install.sh again",
                        symbol = "arrow.triangle.branch", accent = "gray", seconds = 8 }))
                end
            end)
            if not ok then
                updating = false -- refused outright: no callback will come
                error(err, 0)
            end
        end, { fromWidgets = true })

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
                sheetMayBeOpen = true
                wm.dispatch("shell", "trigger", WIDGET, "sheet", if display then "toggle " .. display else "toggle")
            end
            -- Another window or app taking focus (a swipe to a fullscreen Space, Cmd-Tab) closes
            -- the sheet: a hidden island keeps it, and it would pop up again later, unasked.
            -- The island is a non-activating panel, so opening the sheet moves neither.
            local function leave()
                if not sheetMayBeOpen then return end
                sheetMayBeOpen = false
                wm.dispatch("shell", "trigger", WIDGET, "sheet", "close")
            end
            wm.on("window.active", leave)
            wm.on("app.activated", leave)
        end
        if opts.bringHere then
            local function bringIt(ctx: any)
                local saved = wm.store.get(ELSEWHERE_KEY)
                local lastElsewhere: string? = if type(saved) == "string" then saved else nil
                local plan, reason = bring.plan(ctx, lastElsewhere)
                if not plan then
                    say("Nothing to bring", bring.why(reason, lastElsewhere), ctx)
                    -- "No focused workspace" passes (a workspace switch), and a minimized or
                    -- hidden window can come back; keep the window for then.
                    if reason ~= "no workspace" and reason ~= "hidden" then wm.store.set(ELSEWHERE_KEY, nil) end
                    return
                end
                wm.store.set(ELSEWHERE_KEY, nil)
                run(plan)
            end
            actions["signpost.bring"] = bringIt
            wm.command("Signpost: Bring Window Here", bringIt, { reads = READS })
        end
        local listed = {}
        local sheetHotkey: string? = nil
        for _, k in cheatsheet.signpostKeys(opts.keys) do
            local action = actions[k.id]
            if not action or not free[k.id] then continue end
            -- A bad chord (keys = { bring = "Shift+G" } slipped past options) mustn't stop init.luau.
            local ok, err = pcall(wm.keymap.set, cheatsheet.chord(hyper, k.key), action, { reads = READS })
            if not ok then
                wm.log("signpost: couldn't bind " .. k.binding .. " (" .. tostring(err) .. ")")
                continue
            end
            if k.id == "signpost.cheatSheet" then
                sheetHotkey = shown(k.binding)
            else
                table.insert(listed, { id = k.id, binding = shown(k.binding) })
            end
        end

        -- Widget-only switches.
        wm.timer({ afterSeconds = 1 }, function()
            if opts.columnMap then
                wm.dispatch("shell", "unset", "signpost.columnMap")
            else
                wm.dispatch("shell", "set", "signpost.columnMap", "off")
            end
            -- Island components hidden until the pointer reaches the notch (overlays.luau).
            if opts.componentsOnHover then
                wm.dispatch("shell", "set", "signpost.components", "hover")
            else
                wm.dispatch("shell", "unset", "signpost.components")
            end
            if opts.noticePosition == "top" then
                wm.dispatch("shell", "set", "signpost.noticePosition", "top")
            else
                wm.dispatch("shell", "unset", "signpost.noticePosition")
            end
            for _, piece in optionsModule.PIECES do
                local p = opts.positions and opts.positions[piece]
                if p then
                    wm.dispatch("shell", "set", "signpost.position." .. piece, core.positionVar(p))
                else
                    wm.dispatch("shell", "unset", "signpost.position." .. piece)
                end
            end
            if opts.followAppearance then
                wm.dispatch("shell", "unset", "signpost.theme")
            else
                wm.dispatch("shell", "set", "signpost.theme", "dark")
            end
            if opts.style then
                wm.dispatch("shell", "trigger", WIDGET, "style", opts.style)
            end
            -- This half's version, which the widget compares with its own (a reinstall warning).
            wm.dispatch("shell", "set", "signpost.configVersion", VERSION)
            if opts.tint then
                wm.dispatch("shell", "set", "signpost.tint", tostring(opts.tint))
            else
                wm.dispatch("shell", "unset", "signpost.tint")
            end
            -- Left by meeting mode (removed after 0.1.0).
            if wm.store.get(MEETING_KEY) ~= nil then wm.store.set(MEETING_KEY, nil) end
            wm.dispatch("shell", "unset", "signpost.meetingChip")
        end)

        -- Without a tint of its own, Signpost follows macOS's Liquid Glass setting: read it at
        -- start, and again when System Settings loses focus (where it is changed) or after wake.
        if not opts.tint then
            local last: string? = nil
            local function readGlass()
                wm.launch(GLASS_READ, function(result: any)
                    local value = core.glassTint(result)
                    if value and value ~= last then
                        last = value
                        wm.dispatch("shell", "set", "signpost.glassTint", value)
                    end
                end)
            end
            wm.timer({ afterSeconds = 1 }, readGlass)
            wm.on("app.deactivated", readGlass, { filter = { bundleId = SETTINGS_APP } })
            wm.on("system.wake", readGlass)
        end

        -- The keyboard mode goes to the widget for the mode-aware sheet.
        if opts.cheatSheet and opts.sheetFollowsMode then
            -- The mode is global, so every display's instance takes it as is.
            wm.on("keybinds.submap", function(e: any)
                local name = string.gsub(tostring(e.name or "normal"), "[ \t\r\n]+", "-")
                wm.dispatch("shell", "trigger", WIDGET, "mode", name)
            end)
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
        -- Spotlight says which of the rules' apps are installed. Its index can be partial, so an
        -- app it doesn't list gets a second look in the usual app folders; only an app neither
        -- finds leaves the sheet. If either can't tell (no answer, Spotlight off), every app stays.
        wm.timer({ afterSeconds = 1 }, function()
            wm.dispatch("shell", "unset", "signpost.chip") -- from 0.3.0's pause chip
            local ids = cheatsheet.appIds(settings)
            local query = cheatsheet.spotlightQuery(ids)
            if not query then
                publish(settings, extra)
                return
            end
            wm.launch({ "/usr/bin/mdfind", "-attr", "kMDItemCFBundleIdentifier", query }, function(result: any)
                local installed = nil
                if result.status == "exited" and result.code == 0 and not result.stdoutTruncated then
                    installed = cheatsheet.installedFrom(result.stdout)
                else
                    wm.log("signpost: couldn't ask Spotlight for installed apps (" .. tostring(result.status) .. ")")
                end
                local unlisted = if installed then cheatsheet.unlisted(ids, installed) else {}
                if not installed or #unlisted == 0 then
                    extra.installed = installed
                    publish(settings, extra)
                    return
                end
                wm.launch(cheatsheet.appScanArgv(), function(scan: any)
                    local found = if scan.status == "exited" and scan.code == 0 and not scan.stdoutTruncated
                        then cheatsheet.idsFrom(scan.stdout) else nil
                    if found then
                        for id in found do (installed :: any)[id] = true end
                        extra.installed = installed
                    else
                        wm.log("signpost: couldn't look in the app folders (" .. tostring(scan.status)
                            .. "); the sheet shows every app")
                        extra.installed = nil
                    end
                    publish(settings, extra)
                end)
            end)
        end)
    end
end

return core
