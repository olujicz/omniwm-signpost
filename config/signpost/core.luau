-- Signpost's setup, built around an `omniwm` API so tests can pass a fake one
-- (tests/setup.test.luau). setup.luau passes the real one.

local cheatsheet = require("./cheatsheet")
local optionsModule = require("./options")
local VERSION = require("./version")

local core = {}

local WIDGET = "signpost"
-- The sheet key reads only which display is current.
local KEY_READS = { "monitors", "details" }
local CHUNKS_KEY = "signpost.sheetChunks" -- how many signpost.sheet.<n> vars the last publish set
-- macOS's Liquid Glass setting (System Settings › Appearance, Clear … Tinted) as `defaults` keeps it.
local GLASS_READ = { "/usr/bin/defaults", "read", "-g", "NSGlassTintAmount" }
local SETTINGS_APP = "com.apple.systempreferences"

-- The shell var value for the macOS glass setting from a `defaults read` result: the amount
-- (0 Clear … 1 Tinted), "0" when the key isn't there (never changed: Clear), nil when unreadable.
function core.glassTint(result: any): string?
    if result.status ~= "exited" then return nil end
    if result.code ~= 0 then return "0" end
    local n = tonumber((string.gsub(result.stdout or "", "[ \t\r\n]+", "")))
    if n == nil or n ~= n then return nil end
    return tostring(math.clamp(n, 0, 1))
end

-- "glass" -> "Glass", for the palette's command names.
local function capitalized(s: string): string
    return (string.gsub(s, "^[a-z]", string.upper))
end

-- The id of the display you're on, from `e.monitors` ("details" gives each row `current`), as the
-- island's bar.monitorId has it ("display:2"); nil when unknown.
local function currentDisplay(e: any): string?
    for _, m in e.monitors or {} do
        if m.current and m.id ~= nil then
            local id = tostring(m.id)
            return if string.sub(id, 1, 8) == "display:" then id else "display:" .. id
        end
    end
    return nil
end

function core.make(wm: any): (options: any?) -> ()
    local done = false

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

        -- The style switch, kept by the widget across restarts (a `style` option wins at reload).
        for _, style in optionsModule.STYLES do
            wm.command("Signpost Style: " .. capitalized(style), function()
                wm.dispatch("shell", "trigger", WIDGET, "style", style)
            end)
        end

        local sheetHotkey: string? = nil
        if opts.cheatSheet then
            local sheetMayBeOpen = false -- the sheet key was pressed since the last close sent
            local k = cheatsheet.sheetKey(opts.keys and opts.keys.cheatSheet)
            -- A key settings.luau already uses stays with settings.luau.
            local taken = cheatsheet.clash(settings, hyper, k.binding, settingsHyper)
            if taken then
                wm.log("signpost: " .. k.binding .. " is already " .. taken .. " in settings.luau; "
                    .. "pick another key with setup{ keys = { cheatSheet = ... } }")
            else
                -- A chord OmniWM refuses mustn't stop init.luau.
                local ok, err = pcall(wm.keymap.set, hyper .. "+" .. k.key, function(ctx: any)
                    -- The focused display goes along, so the sheet opens there even without a workspace bar.
                    local display = currentDisplay(ctx)
                    sheetMayBeOpen = true
                    wm.dispatch("shell", "trigger", WIDGET, "sheet", if display then "toggle " .. display else "toggle")
                end, { reads = KEY_READS })
                if ok then
                    -- As the sheet names it: spelled out when Signpost's Hyper isn't settings.luau's.
                    sheetHotkey = cheatsheet.shownBinding(k.binding, hyper, settingsHyper)
                else
                    wm.log("signpost: couldn't bind " .. k.binding .. " (" .. tostring(err) .. ")")
                end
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

        -- Widget-only switches.
        wm.timer({ afterSeconds = 1 }, function()
            if opts.columnMap then
                wm.dispatch("shell", "unset", "signpost.columnMap")
            else
                wm.dispatch("shell", "set", "signpost.columnMap", "off")
            end
            -- This half's version, which the widget compares with its own (a reinstall warning).
            wm.dispatch("shell", "set", "signpost.configVersion", VERSION)
            -- Last: a trigger is refused while automation is off or Overview is open, and a
            -- refusal drops the rest of this callback.
            if opts.style then
                wm.dispatch("shell", "trigger", WIDGET, "style", opts.style)
            end
        end)

        -- Signpost follows macOS's Liquid Glass setting: read it at start, and again when System
        -- Settings loses focus (where it is changed) or after wake.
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

        -- The keyboard mode goes to the widget for the mode-aware sheet.
        if opts.cheatSheet then
            -- The mode is global, so every display's instance takes it as is.
            -- Sent only when it changes: each trigger renders the widget on every display.
            local lastMode: string? = nil -- unknown after a reload: the widget may be in any mode
            wm.on("keybinds.submap", function(e: any)
                local name = string.gsub(tostring(e.name or "normal"), "[ \t\r\n]+", "-")
                if name == lastMode then return end
                lastMode = name
                wm.dispatch("shell", "trigger", WIDGET, "mode", name)
            end)
        end

        if not opts.cheatSheet then
            wm.timer({ afterSeconds = 1 }, function()
                forget(0)
            end)
            return
        end

        -- settings.luau as JSON in shell vars signpost.sheet.<n> (a var holds at most 4096
        -- bytes), then count and version; the widget reads them only when the hash matches.
        local extra: { [string]: any } = {
            sheetHotkey = sheetHotkey,
            prefs = { hide = opts.hide, labels = opts.labels },
        }
        -- Spotlight says which of the rules' apps are installed. Its index can be partial, so an
        -- app it doesn't list gets a second look in the usual app folders; only an app neither
        -- finds leaves the sheet. If either can't tell (no answer, Spotlight off), every app stays.
        wm.timer({ afterSeconds = 1 }, function()
            local ids = cheatsheet.appIds(settings)
            local query = cheatsheet.spotlightQuery(ids)
            if not query then
                publish(settings, extra)
                return
            end
            -- The second look: apps Spotlight didn't list, in the app folders.
            local function scan(installed: { [string]: boolean })
                wm.launch(cheatsheet.appScanArgv(), function(result: any)
                    local found = if result.status == "exited" and result.code == 0 and not result.stdoutTruncated
                        then cheatsheet.idsFrom(result.stdout) else nil
                    if found then
                        for id in found do (installed :: any)[id] = true end
                        extra.installed = installed
                    else
                        wm.log("signpost: couldn't look in the app folders (" .. tostring(result.status)
                            .. "); the sheet shows every app")
                        extra.installed = nil
                    end
                    publish(settings, extra)
                end)
            end
            -- Too many apps for one Spotlight query: the app folders alone.
            if #query > cheatsheet.QUERY_MAX then
                scan({})
                return
            end
            wm.launch({ "/usr/bin/mdfind", "-attr", "kMDItemCFBundleIdentifier", query }, function(result: any)
                local installed = nil
                if result.status == "exited" and result.code == 0 and not result.stdoutTruncated then
                    installed = cheatsheet.installedFrom(result.stdout)
                else
                    wm.log("signpost: couldn't ask Spotlight for installed apps (" .. tostring(result.status) .. ")")
                end
                if not installed or #cheatsheet.unlisted(ids, installed) == 0 then
                    extra.installed = installed
                    publish(settings, extra)
                    return
                end
                scan(installed)
            end)
        end)
    end
end

return core
