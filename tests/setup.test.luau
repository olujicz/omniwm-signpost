-- Run: tests/run.sh (or: luau tests/setup.test.luau)
-- setup() against a fake `omniwm`: what each switch registers, and what it cleans up.
local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local calls: { any }
local stored: { [string]: any }
local timers: { () -> () }
local timerWaits: { number } -- each timer's first wait, in seconds (timers' order)
local launches: { any } -- Spotlight queries
local glassReads: { any } -- reads of macOS's glass setting

local function reset(saved: { [string]: any }?)
    calls, timers, timerWaits, launches, glassReads = {}, {}, {}, {}, {}
    stored = saved or {}
end
reset()

-- OmniWM's dispatch and store work only in callbacks, not while init.luau loads: the fake
-- refuses them during setup() as well, so a call made too early fails here too.
local loading = false
local function loaded(what: string)
    if loading then error(what .. " used while init.luau loads; only callbacks may use it", 2) end
end

local handlers: { [string]: any } = {}
local fake = {
    on = function(event: string, fn)
        table.insert(calls, "on " .. event)
        handlers[event] = fn
    end,
    command = function(name: string) table.insert(calls, "command " .. name) end,
    keymap = { set = function(chord: string) table.insert(calls, "key " .. chord) end },
    dispatch = function(...) loaded("dispatch"); table.insert(calls, table.concat({ ... }, " ")) end,
    timer = function(opts, fn)
        -- Kept in the order they would fire: sooner first; repeating ones after their first wait.
        local wait = (opts and (opts.afterSeconds or opts.everySeconds)) or 0
        local at = #timers + 1
        while at > 1 and timerWaits[at - 1] > wait do at -= 1 end
        table.insert(timers, at, fn)
        table.insert(timerWaits, at, wait)
        return { cancel = function() end, rearm = function() return true end }
    end,
    launch = function(argv, fn)
        local list = if argv[1] == "/usr/bin/defaults" then glassReads else launches
        table.insert(list, { argv = argv, fn = fn })
    end,
    log = function(...) table.insert(calls, "log " .. table.concat({ ... }, " ")) end,
    store = {
        get = function(k: string) loaded("store"); return stored[k] end,
        set = function(k: string, v: any) loaded("store"); stored[k] = v end,
    },
}

-- `ctx`: what a timer that reads (windows, …) gets; the others ignore it.
local function runTimers(ctx: any?)
    for _, t in timers do t(ctx) end
end

local function has(prefix: string): boolean
    for _, c in calls do
        if string.sub(c, 1, #prefix) == prefix then return true end
    end
    return false
end

local settings = { general = { hyperKeyModifiers = "Control+Option+Command" }, hotkeys = {}, appRules = {} }

-- Each test gets a fresh copy of the module (setup refuses a second call per module).
local core = require("../config/signpost/core")
local function fresh()
    local setup = core.make(fake)
    return function(...)
        loading = true
        local ok, err = pcall(setup, ...)
        loading = false
        if not ok then error(err, 0) end
    end
end

local setup = fresh()
setup({ settings = settings })
check("both on: Hyper+/", has("key Control+Option+Command+/"))
check("both on: timers (switches, glass, publish)", #timers == 3, #timers)
runTimers()
check("both on: no app rules, no Spotlight", #launches == 0)
check("both on: publishes", has("shell set signpost.sheet.count 1"))
check("both on: remembers chunk count", stored["signpost.sheetChunks"] == 1, stored["signpost.sheetChunks"])

check("both on: mode hook", has("on keybinds.submap"))

-- A settings.luau hotkey with Hyper's modifiers in another order still clashes.
reset()
fresh()({ settings = { general = settings.general, appRules = {},
    hotkeys = { { id = "focusPrevious", binding = "Option+Control+Command+Slash" } } } })
check("clash in any modifier order: key left alone", not has("key Control+Option+Command+/"))
check("clash in any modifier order: logged", has("log signpost: Hyper+Slash is already focusPrevious"))

-- Palette commands, by name.
local commands = {}
local commandOpts = {}
fake.command = function(name: string, fn, opts) table.insert(calls, "command " .. name); commands[name] = fn; commandOpts[name] = opts end

-- Updates are OmniWM's: no palette command, no check, and the old switch is logged.
reset()
fresh()({ settings = settings, updateCheck = false })
runTimers()
check("update: no palette command", commands["Signpost: Update"] == nil)
check("update: no check", #launches == 0 and not has("shell unset signpost.updateAvailable"))
-- MIGRATION(drop in 0.7.0), with REMOVED in options.luau.
check("update: old switch logged", has("log signpost: unknown option updateCheck (gone in 0.5.0: to update, pull your checkout and run install.sh)"))

-- Style: the option reaches the widget at reload; without it the widget keeps what was picked.
reset()
fresh()({ settings = settings, style = "solid" })
runTimers()
check("style option: sent to the widget", has("shell trigger signpost style solid"))
check("style: palette commands", has("command Signpost Style: Glass") and has("command Signpost Style: Solid"))
reset()
fresh()({ settings = settings })
runTimers()
check("no style option: widget keeps its own", not has("shell trigger signpost style"))

-- The config half's version reaches the widget.
reset()
fresh()({ settings = settings })
runTimers()
check("version: published", has("shell set signpost.configVersion " .. require("../config/signpost/version")))

-- Column map switch reaches the widget.
reset()
fresh()({ settings = settings, columnMap = false })
runTimers()
check("column map off: var set", has("shell set signpost.columnMap off"))
reset()
fresh()({ settings = settings })
runTimers()
check("column map on: var cleared", has("shell unset signpost.columnMap"))

-- Second call: refused, nothing registered twice.
local before = #calls
setup({ settings = settings })
check("second call: refused", has("log signpost: setup() already ran"))
check("second call: registers nothing", #calls == before + 1, #calls - before)

-- Sheet off: no Hyper+/, and the old sheet vars are cleared.
reset({ ["signpost.sheetChunks"] = 2 })
fresh()({ settings = settings, cheatSheet = false })
check("sheet off: no Hyper+/", not has("key Control+Option+Command+/"))
check("sheet off: timers (switches, glass, cleanup)", #timers == 3, #timers)
runTimers()
check("sheet off: chunks unset", has("shell unset signpost.sheet.1") and has("shell unset signpost.sheet.2"))
check("sheet off: count and version unset", has("shell unset signpost.sheet.count") and has("shell unset signpost.sheet.version"))
check("sheet off: nothing published", not has("shell set signpost.sheet"))

-- A smaller payload unsets the chunks the last one used.
reset({ ["signpost.sheetChunks"] = 3 })
fresh()({ settings = settings })
runTimers()
check("shrink: stale chunks unset", has("shell unset signpost.sheet.2") and has("shell unset signpost.sheet.3"))
check("shrink: current chunk kept", not has("shell unset signpost.sheet.1"))

-- A key settings.luau already uses is left to settings.luau, and logged.
reset()
fresh()({ settings = { hotkeys = { { id = "toggleFloat", binding = "Hyper+Slash" } } } })
check("clash: not bound", not has("key Control+Option+Command+/"))
check("clash: logged", has("log signpost: Hyper+Slash is already toggleFloat"))

-- A custom key and a custom Hyper.
reset()
fresh()({ settings = settings, hyper = "Control+Option", keys = { cheatSheet = "." } })
check("keys: custom sheet key", has("key Control+Option+."))

-- No sheet: no mode hook.
reset()
fresh()({ settings = settings, cheatSheet = false })
check("no sheet: no mode hook", not has("on keybinds.submap"))

-- The hook passes the mode to the widget.
local submap
fake.on = function(event: string, fn)
    table.insert(calls, "on " .. event)
    if event == "keybinds.submap" then submap = fn end
end
reset()
fresh()({ settings = settings })
check("hook captured", submap ~= nil)
if submap then
    submap({ name = "window", monitors = { { id = 2, current = true } } })
    check("hook: mode trigger, the name only", table.find(calls, "shell trigger signpost mode window") ~= nil)
    local sent = #calls
    submap({ name = "window" })
    check("hook: same mode again, nothing sent", #calls == sent)
    submap({ name = "normal" })
    check("hook: back to normal, sent", has("shell trigger signpost mode normal"))
end

-- Bad options are logged; setup still runs.
reset()
fresh()(true :: any)
check("bad options: logged", has("log signpost: options must be a table"))
reset()
fresh()({ settings = settings, hide = "x" })
check("bad hide: logged, still binds", has("log signpost: hide must be a table") and has("key Control+Option+Command+/"))

-- App rules: Spotlight is asked, and a failed answer still publishes everything.
reset()
fresh()({ settings = { workspaces = { { name = "1" } }, appRules = { { bundleId = "com.a", assignToWorkspace = "1" } } } })
runTimers()
check("spotlight: asked", #launches == 1 and launches[1].argv[1] == "/usr/bin/mdfind")
launches[1].fn({ status = "timed-out", stdout = "", stdoutTruncated = false })
check("spotlight failed: logged", has("log signpost: couldn't ask Spotlight"))
check("spotlight failed: still publishes", has("shell set signpost.sheet.count"))

-- macOS's Liquid Glass setting: read at start and when System Settings loses focus, sent once.
local onDeactivated, deactivatedFilter
fake.on = function(event: string, fn, options)
    table.insert(calls, "on " .. event)
    if event == "app.deactivated" then onDeactivated, deactivatedFilter = fn, options and options.filter end
end
reset()
fresh()({ settings = settings })
runTimers()
check("glass: read at start", #glassReads == 1 and glassReads[1].argv[4] == "NSGlassTintAmount")
glassReads[1].fn({ status = "exited", code = 0, stdout = "0.8505085\n" })
check("glass: amount sent", has("shell set signpost.glassTint 0.8505085"))
check("glass: re-read hooks", has("on app.deactivated") and has("on system.wake")
    and deactivatedFilter and deactivatedFilter.bundleId == "com.apple.systempreferences")
local before = #calls
onDeactivated()
glassReads[2].fn({ status = "exited", code = 0, stdout = "0.8505085\n" })
check("glass: unchanged, not sent again", #calls == before)
onDeactivated()
glassReads[3].fn({ status = "exited", code = 0, stdout = "0\n" })
check("glass: change sent", has("shell set signpost.glassTint 0"))
check("glassTint: missing key is Clear", core.glassTint({ status = "exited", code = 1, stdout = "" }) == "0")
check("glassTint: unreadable", core.glassTint({ status = "timed-out", stdout = "" }) == nil
    and core.glassTint({ status = "exited", code = 0, stdout = "x" }) == nil)
check("glassTint: clamped", core.glassTint({ status = "exited", code = 0, stdout = "2" }) == "1")

-- Review fixes ------------------------------------------------------------------------------
fake.on = function(event: string, fn)
    table.insert(calls, "on " .. event)
    handlers[event] = fn
end
local function published(): string
    local out = {}
    for _, c in calls do
        local chunk = string.match(c, "^shell set signpost%.sheet%.%d+ (.*)$")
        if chunk then table.insert(out, chunk) end
    end
    return table.concat(out)
end

-- A custom Hyper: the sheet lists its own key with Signpost's modifiers, not settings.luau's Hyper.
reset()
fresh()({ settings = settings, hyper = "Control+Option" })
runTimers()
check("own hyper: sheet key spelled out", string.find(published(), "\"sheetHotkey\":\"Control+Option+Slash\"", 1, true) ~= nil)
reset()
fresh()({ settings = settings })
runTimers()
check("same hyper: sheet keeps Hyper+Slash", string.find(published(), '"sheetHotkey":"Hyper+Slash"', 1, true) ~= nil, published())

-- settings.luau's "Hyper+Slash" means its own Hyper: no clash with a different Signpost Hyper.
reset()
fresh()({ settings = { general = settings.general, appRules = {}, hotkeys = { { id = "toggleFloat", binding = "Hyper+Slash" } } },
    hyper = "Control+Option+Command+Shift" })
check("other hyper: no false clash", has("key Control+Option+Command+Shift+/") and not has("log signpost: Hyper+Slash is already"))
-- …and a real clash across the two spellings is still caught.
reset()
fresh()({ settings = { general = settings.general, appRules = {},
    hotkeys = { { id = "toggleFloat", binding = "Hyper+Shift+Slash" } } }, hyper = "Control+Option+Command+Shift" })
check("other hyper: real clash caught", not has("key Control+Option+Command+Shift+/"))

-- A chord keymap.set refuses is logged; the rest of setup goes on.
local realSet = fake.keymap.set
fake.keymap.set = function(chord: string, fn)
    if string.sub(chord, -1) == "/" then error("bad chord") end
    realSet(chord, fn)
end
reset()
local ok = pcall(function() fresh()({ settings = settings }) end)
runTimers()
check("refused chord: setup carries on", ok and has("shell set signpost.sheet.count"))
check("refused chord: logged", has("log signpost: couldn't bind Hyper+Slash"))
fake.keymap.set = realSet

-- A partial Spotlight index doesn't hide installed apps: what mdfind misses gets a look in the
-- app folders, and when that can't tell either, every app stays on the sheet.
local appSettings = { workspaces = { { name = "1" } }, appRules = {
    { bundleId = "com.a", assignToWorkspace = "1" }, { bundleId = "com.B", assignToWorkspace = "1" },
    { bundleId = "com.c", assignToWorkspace = "1" } } }
local function onSheet(id: string): boolean
    return string.find(published(), '"' .. id .. '"', 1, true) ~= nil
end
reset()
fresh()({ settings = appSettings })
runTimers()
launches[1].fn({ status = "exited", code = 0, stdout = "/Applications/A.app kMDItemCFBundleIdentifier = com.a\n" })
check("spotlight partial: app folders looked at", #launches == 2 and launches[2].argv[1] == "/bin/sh"
    and string.find(launches[2].argv[3], "/Applications", 1, true) ~= nil, #launches)
check("spotlight partial: nothing published before the second look", published() == "")
launches[2].fn({ status = "exited", code = 0, stdout = "com.a\ncom.b\n" })
check("spotlight partial: found in a folder, kept", onSheet("com.a") and onSheet("com.B"), published())
check("spotlight partial: in neither, dropped", not onSheet("com.c"), published())
reset()
fresh()({ settings = appSettings })
runTimers()
launches[1].fn({ status = "exited", code = 0, stdout = "kMDItemCFBundleIdentifier = com.a\n" })
launches[2].fn({ status = "exited", code = 0, stdout = "" })
check("app folders unreadable: every app kept", onSheet("com.a") and onSheet("com.B") and onSheet("com.c"), published())
check("app folders unreadable: logged", has("log signpost: couldn't look in the app folders"))
reset()
fresh()({ settings = appSettings })
runTimers()
launches[1].fn({ status = "exited", code = 0, stdout = "kMDItemCFBundleIdentifier = com.a\nkMDItemCFBundleIdentifier = com.b\n"
    .. "kMDItemCFBundleIdentifier = com.c\n" })
check("spotlight lists all: no second look", #launches == 1 and onSheet("com.c"), #launches)
-- Too many apps for one launch argument (OmniWM's limit is 4096 bytes): the app folders alone.
local manyRules = {}
for i = 1, 150 do
    table.insert(manyRules, { bundleId = "com.example.application" .. i, assignToWorkspace = "1" })
end
reset()
fresh()({ settings = { workspaces = { { name = "1" } }, appRules = manyRules } })
runTimers()
check("many apps: no Spotlight, app folders", #launches == 1 and launches[1].argv[1] == "/bin/sh", #launches)
launches[1].fn({ status = "exited", code = 0, stdout = "com.example.application7\n" })
check("many apps: found kept, others dropped", onSheet("com.example.application7")
    and not onSheet("com.example.application8"), published())

-- The sheet key reads only what it needs: the display you're on.
reset()
local keyReads = {}
fake.keymap.set = function(chord: string, fn, o) table.insert(calls, "key " .. chord); keyReads[chord] = table.concat(o.reads, ",") end
fresh()({ settings = settings })
check("reads: sheet key, the current display", keyReads["Control+Option+Command+/"] == "monitors,details", keyReads["Control+Option+Command+/"])

-- The sheet closes when another window or app takes focus (a swipe to a fullscreen Space),
-- once per opening.
reset()
local keyed = {}
fake.keymap.set = function(chord: string, fn) table.insert(calls, "key " .. chord); keyed[chord] = fn end
fresh()({ settings = settings })
check("sheet: focus hooks", has("on window.active") and has("on app.activated"))
handlers["window.active"]({})
check("sheet: never opened, nothing to close", not has("shell trigger signpost sheet close"))
keyed["Control+Option+Command+/"]({ monitors = { { id = "1", current = true } } })
handlers["app.activated"]({ bundleId = "com.apple.Safari" })
check("sheet: focus moved, closed", has("shell trigger signpost sheet close"))
local closes = #calls
handlers["window.active"]({})
check("sheet: closed once", #calls == closes)

if failures > 0 then
    error(failures .. " failure(s)")
end
print("ok: setup")
