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
local newest: any -- the timer added last
local launches: { any } -- Spotlight queries
local glassReads: { any } -- reads of macOS's glass setting
local checks: { any } -- signpost-update --check (updatecheck.luau)

local function reset(saved: { [string]: any }?)
    calls, timers, timerWaits, launches, glassReads, checks = {}, {}, {}, {}, {}, {}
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
        newest = fn
    end,
    launch = function(argv, fn)
        local list = if argv[1] == "/usr/bin/defaults" then glassReads
            elseif string.find(argv[3] or "", "--check", 1, true) then checks else launches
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
check("both on: notice hook", has("on window.update_state"))
check("both on: Hyper+I", has("key Control+Option+Command+I"))
check("both on: Hyper+/", has("key Control+Option+Command+/"))
check("both on: timers (elsewhere start-up, switches, glass, publish, update check: last answer, first check, hourly)", #timers == 7, #timers)
runTimers()
check("both on: no app rules, no Spotlight", #launches == 0)
check("both on: publishes", has("shell set signpost.sheet.count 1"))
check("both on: remembers chunk count", stored["signpost.sheetChunks"] == 1, stored["signpost.sheetChunks"])

check("both on: mode hook", has("on keybinds.submap"))
check("both on: old chip var cleared", has("shell unset signpost.chip"))

-- Float/tile notices: your own toggle too, without "you toggled it"; rules' changes as before.
local function state(override: string?)
    return { id = "w1", floating = override == "force-float", windows = { { id = "w1", floating = true, app = "Finder",
        manualOverride = override } }, workspaces = {} }
end
local function shown(): { string }
    local out = {}
    for _, c in calls do
        if string.find(c, "shell trigger signpost show", 1, true) then table.insert(out, c) end
    end
    return out
end
local update = handlers["window.update_state"]
update(state("force-float"))
check("own toggle: notice", #shown() == 1)
check("own toggle: no 'you toggled it'", #shown() == 1 and string.find(shown()[1], "toggled", 1, true) == nil, shown()[1])
update(state(nil))
check("own toggle back: notice", #shown() == 2)
update(state(nil))
check("rule change: notice with its reason", #shown() == 3 and string.find(shown()[3], "OmniWM's guess", 1, true) ~= nil, shown()[3])

-- Opened elsewhere: only after the start-up window (OmniWM admits every window at launch).
local function opened(visible: boolean): any
    return { id = "n1", workspaceName = "3", workspaceId = "ws3",
        windows = { { id = "n1", app = "Slack", workspace = "3" } },
        workspaces = { { id = "ws3", name = "3", visible = visible } } }
end
reset()
fresh()({ settings = settings })
local open = handlers["window.open"]
check("elsewhere: hook", open ~= nil)
open(opened(false))
check("elsewhere: quiet while starting up", #shown() == 0)
runTimers()
open(opened(false))
check("elsewhere: notice once started", #shown() == 1)
open(opened(true))
check("elsewhere: visible workspace, none", #shown() == 1)
reset()
handlers["window.open"] = nil
fresh()({ settings = settings, noticeOpenedElsewhere = false, bringHere = false })
check("elsewhere and bring off: no hook", handlers["window.open"] == nil)

-- Bring: Hyper+G brings the last window that opened elsewhere next to the focused one.
reset()
fresh()({ settings = settings })
check("bring: Hyper+G bound", has("key Control+Option+Command+G"))
check("bring: palette command", has("command Signpost: Bring Window Here"))
runTimers()
open = handlers["window.open"]
local keyed = {}
fake.keymap.set = function(chord: string, fn) table.insert(calls, "key " .. chord); keyed[chord] = fn end
reset()
fresh()({ settings = settings })
runTimers()
open = handlers["window.open"]
open(opened(false))
check("bring: notice names the key", #shown() == 1 and string.find(shown()[1], "G to bring it here", 1, true) ~= nil, shown()[1])
local here = { windowId = "f1",
    windows = { { id = "n1", app = "Slack", workspace = "3" }, { id = "f1", app = "Code", workspace = "1" } },
    workspaces = { { id = "ws1", name = "1", focused = true }, { id = "ws3", name = "3" } } }
keyed["Control+Option+Command+G"](here)
check("bring: summoned next to the focused window", has("window summon-right n1") and has("window focus n1"))
local before2 = #calls
keyed["Control+Option+Command+G"](here)
check("bring: once only, then says so", #calls == before2 + 1 and #shown() == 2
    and string.find(shown()[2], "Nothing to bring", 1, true) ~= nil, shown()[2])

-- elsewhere notices off, bring on: remembered quietly.
reset()
fresh()({ settings = settings, noticeOpenedElsewhere = false })
runTimers()
handlers["window.open"](opened(false))
check("bring without notices: no notice", #shown() == 0)
keyed["Control+Option+Command+G"](here)
check("bring without notices: still brings", has("window summon-right n1"))

-- Bring says why it can't: a window put in a scratchpad stays there.
reset()
fresh()({ settings = settings })
runTimers()
handlers["window.open"](opened(false))
local stashed = table.clone(here)
stashed.windows = { { id = "n1", app = "Slack", workspace = "3", scratchpad = true }, here.windows[2] }
keyed["Control+Option+Command+G"](stashed)
local said = shown()
check("bring: says the window is in a scratchpad", not has("window summon-right n1")
    and string.find(said[#said] or "", "in a scratchpad", 1, true) ~= nil, said[#said])

-- Two Signpost keys on one chord: the first keeps it, the other is logged and left unbound.
reset()
fresh()({ settings = settings, keys = { bring = "I" } })
local onI = 0
for _, c in calls do
    if c == "key Control+Option+Command+I" then onI += 1 end
end
check("same key twice: bound once", onI == 1, onI)
check("same key twice: logged", has("log signpost: Hyper+I is already signpost.windowState"))

-- A settings.luau hotkey with Hyper's modifiers in another order still clashes.
reset()
fresh()({ settings = { general = settings.general, appRules = {},
    hotkeys = { { id = "focusPrevious", binding = "Option+Control+Command+G" } } } })
check("clash in any modifier order: G left alone", not has("key Control+Option+Command+G"))
check("clash in any modifier order: logged", has("log signpost: Hyper+G is already focusPrevious"))

-- Meeting mode: palette toggle; the call comes here, notices pause, then it goes back.
local commands = {}
local commandOpts = {}
fake.command = function(name: string, fn, opts) table.insert(calls, "command " .. name); commands[name] = fn; commandOpts[name] = opts end

-- "Signpost: Update": in the palette and for the widget's notice, runs signpost-update in the
-- background; a launch that fails is told in a notice.
reset()
fresh()({ settings = settings, updateCheck = false })
local updateCmd = commands["Signpost: Update"]
check("update: palette command, even with the check off", updateCmd ~= nil)
check("update: callable from the widget", commandOpts["Signpost: Update"] ~= nil and commandOpts["Signpost: Update"].fromWidgets == true)
updateCmd({})
local launched = launches[#launches]
check("update: runs signpost-update --background", launched ~= nil and string.find(launched.argv[3], "signpost-update", 1, true) ~= nil
    and string.find(launched.argv[3], "--background", 1, true) ~= nil)
launched.fn({ status = "exited", code = 0 })
local function said(text: string): boolean
    for _, c in calls do
        if string.find(c, text, 1, true) then return true end
    end
    return false
end
check("update: started, quiet", not said("Can't update Signpost"))
launched.fn({ status = "exited", code = 127 })
check("update: didn't start, notice", said("Can't update Signpost") and has("log signpost: couldn't start signpost-update"))
-- One launch at a time: a second request while the first runs starts nothing.
reset()
fresh()({ settings = settings, updateCheck = false })
updateCmd = commands["Signpost: Update"]
updateCmd({})
updateCmd({})
check("update: not launched twice while running", #launches == 1, #launches)
check("update: second request logged", has("log signpost: signpost-update is already starting"))
launches[1].fn({ status = "exited", code = 0 })
updateCmd({})
check("update: launched again once the first is done", #launches == 2, #launches)

reset()
fresh()({ settings = settings })
runTimers()
check("meeting: no key by default", not has("key Control+Option+Command+Y"))
local toggle = commands["Signpost: Meeting Mode"]
check("meeting: palette command", toggle ~= nil)
local call = { windowId = "f1",
    windows = { { id = "z1", bundleId = "us.zoom.xos", app = "zoom.us", title = "Zoom Meeting", workspace = "5" },
        { id = "f1", app = "Code", workspace = "1" } },
    workspaces = { { id = "ws1", name = "1", focused = true }, { id = "ws5", name = "5" } },
    monitors = { { id = "2", current = true } } }
toggle(call)
check("meeting on: call summoned", has("window summon-right z1"))
check("meeting on: chip", has("shell set signpost.meetingChip {"))
update = handlers["window.update_state"]
local shownBefore = #shown()
update(state("force-float"))
check("meeting on: notices paused", #shown() == shownBefore)
local back = table.clone(call)
back.windows = { { id = "z1", bundleId = "us.zoom.xos", workspace = "1" }, { id = "f1", workspace = "1" } }
toggle(back)
check("meeting off: call sent back", has("window move-to-workspace z1 5"))
check("meeting off: chip off", has("shell unset signpost.meetingChip"))
update(state(nil))
check("meeting off: notices back", #shown() == shownBefore + 1)
-- Closing the call's window ends meeting mode without moving anything.
toggle(call)
local moves = 0
for _, c in calls do if string.find(c, "move-to-workspace", 1, true) then moves += 1 end end
handlers["window.close"]({ id = "z1" })
toggle(call) -- starts again (it was off), rather than stopping
local moves2 = 0
for _, c in calls do if string.find(c, "move-to-workspace", 1, true) then moves2 += 1 end end
check("meeting: closing the call ends it, nothing sent back", moves2 == moves)
-- The chip follows the call: to the display its window is on after it moved there.
local function chipSent(): string?
    local last = nil
    for _, c in calls do
        local chip = string.match(c, "^shell set signpost%.meetingChip (%{.*)$")
        if chip then last = chip end
    end
    return last
end
reset()
fresh()({ settings = settings })
runTimers()
commands["Signpost: Meeting Mode"](call)
local moved = table.clone(call)
moved.windows = { { id = "z1", bundleId = "us.zoom.xos", app = "zoom.us", workspace = "1", monitor = "3" } }
local sentBefore = #calls
handlers["window.move_to_workspace"](moved)
check("meeting: chip follows the call to its display", (chipSent() or ""):find("display:3", 1, true) ~= nil, chipSent())
check("meeting: chip saved where it is", stored["signpost.meeting"].chip == chipSent())
local sentAfter = #calls
handlers["monitor.layout_changed"](moved)
check("meeting: same display, nothing sent again", #calls == sentAfter and sentAfter > sentBefore)
handlers["window.moved"]({ windows = moved.windows }) -- no meeting change: still quiet
check("meeting: a move on the same display is quiet", #calls == sentAfter)
reset()
fresh()({ settings = settings, meetingMode = false, keys = { meeting = "Y" } })
check("meeting off switch: no command, no key", not has("command Signpost: Meeting Mode") and not has("key Control+Option+Command+Y"))
reset()
fresh()({ settings = settings, keys = { meeting = "Y" } })
check("meeting key when given", has("key Control+Option+Command+Y"))

-- Appearance switch reaches the widget.
reset()
fresh()({ settings = settings, followAppearance = false })
runTimers()
check("appearance off: always dark", has("shell set signpost.theme dark"))
reset()
fresh()({ settings = settings })
runTimers()
check("appearance on: var cleared", has("shell unset signpost.theme"))

-- Style: the option reaches the widget at reload; without it the widget keeps what was picked.
reset()
fresh()({ settings = settings, style = "solid" })
runTimers()
check("style option: sent to the widget", has("shell trigger signpost style solid"))
check("style: palette commands", has("command Signpost Style: Glass") and has("command Signpost Style: Solid"))
check("tint option: var set", (function()
    reset()
    fresh()({ settings = settings, tint = 0.7 })
    runTimers()
    return has("shell set signpost.tint 0.7")
end)())
reset()
fresh()({ settings = settings })
runTimers()
check("no style option: widget keeps its own", not has("shell trigger signpost style"))
check("no tint option: var cleared", has("shell unset signpost.tint"))

-- The config half's version, and the update check switch, reach the widget.
reset()
fresh()({ settings = settings })
runTimers()
check("version: published", has("shell set signpost.configVersion " .. require("../config/signpost/version")))
check("update check on: nothing newer yet, var cleared", has("shell unset signpost.updateAvailable"))
check("update check on: asks signpost-update --check", #checks == 1, #checks)
reset()
fresh()({ settings = settings, updateCheck = false })
runTimers()
check("update check off: no check, var cleared", #checks == 0 and has("shell unset signpost.updateAvailable"))

-- Column map switch reaches the widget.
reset()
fresh()({ settings = settings, columnMap = false })
runTimers()
check("column map off: var set", has("shell set signpost.columnMap off"))
reset()
fresh()({ settings = settings })
runTimers()
check("column map on: var cleared", has("shell unset signpost.columnMap"))
check("notice position default: var cleared", has("shell unset signpost.noticePosition"))
check("components on hover: off by default, var cleared", has("shell unset signpost.components"))
reset()
fresh()({ settings = settings, componentsOnHover = true })
runTimers()
check("components on hover: var set", has("shell set signpost.components hover"))
reset()
fresh()({ settings = settings, noticePosition = "top" })
runTimers()
check("notice position top: var set", has("shell set signpost.noticePosition top"))
check("positions unset by default", has("shell unset signpost.position.notice")
    and has("shell unset signpost.position.columnMap") and has("shell unset signpost.position.meetingChip"))
reset()
fresh()({ settings = settings, positions = { notice = "topRight", columnMap = { at = "bottomLeft", x = 4.4, y = -20 } } })
runTimers()
check("positions: notice var", has("shell set signpost.position.notice topTrailing 0 0"))
check("positions: map var, nudge in whole points", has("shell set signpost.position.columnMap bottomLeading 4 -20"))
check("positions: chip left alone", has("shell unset signpost.position.meetingChip"))

-- noticeOwnToggles = false: your toggles stay quiet, rules' changes still show.
reset()
fresh()({ settings = settings, noticeOwnToggles = false })
update = handlers["window.update_state"]
update(state("force-float"))
update(state(nil))
check("own toggles off: no notice", #shown() == 0)
update(state(nil))
check("own toggles off: rule change still shows", #shown() == 1)

-- Second call: refused, nothing registered twice.
local before = #calls
setup({ settings = settings })
check("second call: refused", has("log signpost: setup() already ran"))
check("second call: registers nothing", #calls == before + 1, #calls - before)

-- Notices off: no hook, no Hyper+I, no palette looks; the sheet still works.
reset()
fresh()({ settings = settings, notices = false })
check("notices off: no hook", not has("on window.update_state"))
check("notices off: no Hyper+I", not has("key Control+Option+Command+I"))
check("notices off: no looks", not has("command Signpost Look"))
check("notices off: Hyper+/ still bound", has("key Control+Option+Command+/"))

-- Sheet off: no Hyper+/, and the old sheet vars are cleared.
reset({ ["signpost.sheetChunks"] = 2 })
fresh()({ settings = settings, cheatSheet = false })
check("sheet off: no Hyper+/", not has("key Control+Option+Command+/"))
check("sheet off: Hyper+I still bound", has("key Control+Option+Command+I"))
check("sheet off: timers (elsewhere start-up, switches, glass, cleanup, update check: last answer, first check, hourly)", #timers == 7, #timers)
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
fresh()({ settings = { hotkeys = { { id = "toggleFloat", binding = "Hyper+I" } } } })
check("clash: Hyper+I not bound", not has("key Control+Option+Command+I"))
check("clash: logged", has("log signpost: Hyper+I is already toggleFloat"))
check("clash: Hyper+/ still bound", has("key Control+Option+Command+/"))

-- Custom keys and a custom Hyper.
reset()
fresh()({ settings = settings, hyper = "Control+Option", keys = { windowState = "w", cheatSheet = "." } })
check("keys: custom window-state key", has("key Control+Option+W"))
check("keys: custom sheet key", has("key Control+Option+."))

-- Both mode features off: no hook at all.
reset()
fresh()({ settings = settings, sheetFollowsMode = false })
check("sheet not following the mode: no hook", not has("on keybinds.submap"))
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
end

-- Bad options are logged; setup still runs.
reset()
fresh()(true :: any)
check("bad options: logged", has("log signpost: options must be a table"))
reset()
fresh()({ settings = settings, hide = "x" })
check("bad hide: logged, still binds", has("log signpost: hide must be a table") and has("key Control+Option+Command+I"))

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
reset()
fresh()({ settings = settings, tint = 0.5 })
runTimers()
check("glass: own tint, not read", #glassReads == 0 and not has("on app.deactivated"))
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

-- A custom Hyper: the sheet lists Signpost's keys with Signpost's modifiers, not settings.luau's Hyper.
reset()
fresh()({ settings = settings, hyper = "Control+Option" })
runTimers()
check("own hyper: sheet spells the key out", string.find(published(), '"binding":"Control+Option+I"', 1, true) ~= nil,
    published())
check("own hyper: sheet key spelled out", string.find(published(), "\"sheetHotkey\":\"Control+Option+Slash\"", 1, true) ~= nil)
reset()
fresh()({ settings = settings })
runTimers()
check("same hyper: sheet keeps Hyper+I", string.find(published(), '"binding":"Hyper+I"', 1, true) ~= nil)

-- settings.luau's "Hyper+I" means its own Hyper: no clash with a different Signpost Hyper.
reset()
fresh()({ settings = { general = settings.general, appRules = {}, hotkeys = { { id = "toggleFloat", binding = "Hyper+I" } } },
    hyper = "Control+Option+Command+Shift" })
check("other hyper: no false clash", has("key Control+Option+Command+Shift+I") and not has("log signpost: Hyper+I is already"))
-- …and a real clash across the two spellings is still caught.
reset()
fresh()({ settings = { general = settings.general, appRules = {},
    hotkeys = { { id = "toggleFloat", binding = "Hyper+Shift+I" } } }, hyper = "Control+Option+Command+Shift" })
check("other hyper: real clash caught", not has("key Control+Option+Command+Shift+I"))

-- A chord keymap.set refuses is logged; the rest of setup goes on.
local realSet = fake.keymap.set
fake.keymap.set = function(chord: string, fn)
    if string.sub(chord, -1) == "I" then error("bad chord") end
    realSet(chord, fn)
end
reset()
local ok = pcall(function() fresh()({ settings = settings }) end)
check("refused chord: setup carries on", ok and has("key Control+Option+Command+/"))
check("refused chord: logged", has("log signpost: couldn't bind Hyper+I"))
fake.keymap.set = realSet

-- Meeting mode survives a reload: the chip comes back and the window still goes home.
reset()
fresh()({ settings = settings })
runTimers()
commands["Signpost: Meeting Mode"](call)
check("meeting saved", type(stored["signpost.meeting"]) == "table" and stored["signpost.meeting"].id == "z1"
    and stored["signpost.meeting"].from == "5")
local saved = stored
reset(saved)
fresh()({ settings = settings })
runTimers()
check("reload: chip back", has("shell set signpost.meetingChip {") and not has("shell unset signpost.meetingChip"))
commands["Signpost: Meeting Mode"](back)
check("reload: call sent back", has("window move-to-workspace z1 5"))
check("reload: meeting cleared", stored["signpost.meeting"] == nil)
-- The call closed during the reload: no chip, nothing to send back, notices not paused.
reset({ ["signpost.meeting"] = { id = "z1", from = "5", chip = "{}" } })
fresh()({ settings = settings })
runTimers({ windows = { { id = "a1" } } })
check("reload, call closed: chip off", has("shell unset signpost.meetingChip") and not has("shell set signpost.meetingChip {"))
check("reload, call closed: meeting dropped", stored["signpost.meeting"] == nil)
reset({ ["signpost.meeting"] = { id = "z1", from = "5", chip = "{}" } })
fresh()({ settings = settings })
runTimers({ windows = { { id = "z1" } } })
check("reload, call open: chip back", has("shell set signpost.meetingChip {") and not has("shell unset signpost.meetingChip"))
reset({ ["signpost.meeting"] = { id = "z1", from = "5", chip = "{}" } })
fresh()({ settings = settings, meetingMode = false })
runTimers()
check("meeting mode off: saved meeting dropped", stored["signpost.meeting"] == nil and has("shell unset signpost.meetingChip"))

-- Bring keeps the window when there is no focused workspace for a moment.
reset()
fresh()({ settings = settings })
runTimers()
handlers["window.open"](opened(false))
local noWorkspace = { windowId = "f1", windows = here.windows, workspaces = {} }
keyed["Control+Option+Command+G"](noWorkspace)
keyed["Control+Option+Command+G"](here)
check("bring after no workspace: still brings", has("window summon-right n1"))

-- After a reload, the other windows' overrides are learnt from the first event, so un-toggling
-- one of them is still your own toggle (quiet with noticeOwnToggles = false).
reset()
fresh()({ settings = settings, noticeOwnToggles = false })
local upd = handlers["window.update_state"]
upd({ id = "w2", windows = { { id = "w1", manualOverride = "force-float" }, { id = "w2", app = "Notes" } }, workspaces = {} })
local afterFirst = #shown()
upd({ id = "w1", windows = { { id = "w1", app = "Finder" }, { id = "w2", app = "Notes" } }, workspaces = {} })
check("reload: un-toggle known as your own", #shown() == afterFirst, #shown())

-- The bring key's window survives a reload (omniwm.store).
reset()
fresh()({ settings = settings })
runTimers()
handlers["window.open"](opened(false))
check("bring memory: saved", stored["signpost.lastElsewhere"] == "n1", stored["signpost.lastElsewhere"])
reset(stored)
fresh()({ settings = settings })
keyed["Control+Option+Command+G"](here)
check("bring memory: brings after a reload", has("window summon-right n1"))
check("bring memory: used up", stored["signpost.lastElsewhere"] == nil)
-- A minimized window isn't brought, and is kept for when it's back; a closed one is forgotten.
reset()
fresh()({ settings = settings })
runTimers()
handlers["window.open"](opened(false))
local minimizedHere = table.clone(here)
minimizedHere.windows = { { id = "n1", app = "Slack", workspace = "3", minimized = true }, here.windows[2] }
keyed["Control+Option+Command+G"](minimizedHere)
said = shown()
check("bring minimized: not brought, says so", not has("window summon-right n1")
    and string.find(said[#said] or "", "minimized", 1, true) ~= nil, said[#said])
check("bring minimized: kept", stored["signpost.lastElsewhere"] == "n1")
handlers["window.close"]({ id = "n1" })
check("bring: closed window forgotten", stored["signpost.lastElsewhere"] == nil)

-- A meeting saved before a reload counts at once, before the 1 s timer: a toggle ends it
-- (sending the call back) instead of starting another, and notices stay paused.
reset({ ["signpost.meeting"] = { id = "z1", from = "5", chip = "{}", bundle = "us.zoom.xos" } })
fresh()({ settings = settings })
local quiet = #shown()
local withCall = state("force-float")
table.insert(withCall.windows, { id = "z1", bundleId = "us.zoom.xos", workspace = "1" })
handlers["window.update_state"](withCall)
check("reload, before restore: notices paused", #shown() == quiet, #shown())
check("reload, before restore: chip back", has("shell set signpost.meetingChip {}"))
commands["Signpost: Meeting Mode"](back)
check("reload, before restore: toggle ends it and sends the call back", has("window move-to-workspace z1 5")
    and stored["signpost.meeting"] == nil, stored["signpost.meeting"])
reset({ ["signpost.meeting"] = { id = "z1", from = "5", chip = "{}" } })
fresh()({ settings = settings })
commands["Signpost: Meeting Mode"](back)
runTimers({ windows = back.windows, workspaces = back.workspaces })
check("reload, toggled before the timer: stays off", stored["signpost.meeting"] == nil
    and not has("window summon-right"), stored["signpost.meeting"])

-- The from workspace is gone: the call stays where it is, and that is said.
reset()
fresh()({ settings = settings })
runTimers()
commands["Signpost: Meeting Mode"](call)
local noWs5 = table.clone(back)
noWs5.workspaces = { { id = "ws1", name = "1", focused = true } }
commands["Signpost: Meeting Mode"](noWs5)
check("from gone: nothing moved", not has("window move-to-workspace z1 5"))
check("from gone: logged", has("log signpost: meeting mode: workspace 5 is gone"))
check("from gone: meeting off", stored["signpost.meeting"] == nil and has("shell unset signpost.meetingChip"))
reset({ ["signpost.meeting"] = { id = "z1", from = "5", chip = "{}" } })
fresh()({ settings = settings })
runTimers({ windows = { { id = "z1", workspace = "1" } }, workspaces = { { name = "1" } } })
check("reload, from gone: logged and dropped", has("log signpost: meeting mode: workspace 5 is gone")
    and stored["signpost.meeting"] ~= nil and stored["signpost.meeting"].from == nil)

-- Zoom and Teams swap the pre-join window for the meeting's: meeting mode follows.
reset()
fresh()({ settings = settings })
runTimers()
commands["Signpost: Meeting Mode"](call)
local swapped = { id = "z1", bundleId = "us.zoom.xos", windowId = "f1",
    windows = { { id = "z2", bundleId = "us.zoom.xos", app = "zoom.us", title = "Zoom Meeting", workspace = "5" },
        { id = "f1", app = "Code", workspace = "1" } },
    workspaces = call.workspaces, monitors = call.monitors }
local offsBefore = 0
for _, c in calls do if c == "shell unset signpost.meetingChip" then offsBefore += 1 end end
local function offsNow(): number
    local n = 0
    for _, c in calls do if c == "shell unset signpost.meetingChip" then n += 1 end end
    return n
end
handlers["window.close"](swapped)
check("swap: new call window brought here", has("window summon-right z2"))
check("swap: meeting goes on with it", stored["signpost.meeting"] ~= nil and stored["signpost.meeting"].id == "z2"
    and stored["signpost.meeting"].from == "5", stored["signpost.meeting"] and stored["signpost.meeting"].id)
check("swap: chip not turned off", offsNow() == offsBefore)
-- The new window isn't there yet: wait, then carry on with it.
reset()
fresh()({ settings = settings })
runTimers()
commands["Signpost: Meeting Mode"](call)
local homeLeft = { id = "z1", bundleId = "us.zoom.xos",
    windows = { { id = "h1", bundleId = "us.zoom.xos", title = "Zoom Workplace", workspace = "5" }, { id = "f1", workspace = "1" } },
    workspaces = call.workspaces }
local timersBefore = #timers
offsBefore = offsNow()
handlers["window.close"](homeLeft)
check("swap pending: not ended yet", stored["signpost.meeting"] ~= nil and offsNow() == offsBefore)
check("swap pending: a grace timer", #timers == timersBefore + 1, #timers - timersBefore)
newest(swapped)
check("swap late: carried on", stored["signpost.meeting"] ~= nil and stored["signpost.meeting"].id == "z2")
-- Only the home window is left after the wait: the call ended.
reset()
fresh()({ settings = settings })
runTimers()
commands["Signpost: Meeting Mode"](call)
offsBefore = offsNow()
handlers["window.close"](homeLeft)
newest(homeLeft)
check("hung up: meeting off, home window left alone", stored["signpost.meeting"] == nil
    and offsNow() == offsBefore + 1 and not has("window summon-right h1"))
-- Toggled off during the wait: the timer does nothing.
reset()
fresh()({ settings = settings })
runTimers()
commands["Signpost: Meeting Mode"](call)
handlers["window.close"](homeLeft)
commands["Signpost: Meeting Mode"](back)
local afterOff = #calls
newest(swapped)
check("toggled off during the wait: timer does nothing", #calls == afterOff and stored["signpost.meeting"] == nil, #calls - afterOff)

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

-- window.open fires for every window: it reads only what the opened-elsewhere notice needs;
-- window.update_state keeps the full set (the notice describes columns, rules, displays).
local eventReads: { [string]: { string } } = {}
local plainOn = fake.on
fake.on = function(event: string, fn, options)
    plainOn(event, fn)
    eventReads[event] = options and options.reads
end
reset()
fresh()({ settings = settings })
local openReads = table.concat(eventReads["window.open"] or {}, ",")
-- A workspace row has `visible` and `displayName` only with "details" (without it every new
-- window looked out of sight); the display you're on needs the monitors.
check("open reads: rows, monitors and their details", openReads == "windows,workspaces,monitors,details", openReads)
check("update_state reads: the full set", #(eventReads["window.update_state"] or {}) == 7)
fake.on = plainOn

-- The sheet closes when another window or app takes focus (a swipe to a fullscreen Space),
-- once per opening.
reset()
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
