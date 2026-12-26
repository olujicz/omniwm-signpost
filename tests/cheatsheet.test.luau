-- Run: tests/run.sh (or: luau tests/cheatsheet.test.luau)
-- Ported from TileCue's OmniWMSettingsTests.swift (Luau tables
-- instead of TOML; apps are bundle ids, since the sheet shows their icons).
local cheatsheet = require("../config/signpost/cheatsheet")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local function same(a: any, b: any): boolean
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in a do
        if not same(v, b[k]) then return false end
    end
    for k in b do
        if a[k] == nil then return false end
    end
    return true
end

local m = cheatsheet.model({})
-- An empty file still gets undo and redo (see "filled" below).
check("emptyFileGivesDefaults", m.hyper == "Control+Option+Command" and #m.hotkeys == 2 and #m.switcher == 0
    and #m.modeKeys == 0 and #m.workspaces == 0 and #m.floating == 0)

m = cheatsheet.model({ general = { hyperKeyModifiers = "Control+Option" } })
check("reads hyper", m.hyper == "Control+Option", m.hyper)

m = cheatsheet.model({ hotkeys = {
    { binding = "Hyper+S", id = "toggleScratchpad.1" },
    { binding = "Unassigned", id = "toggleScratchpad.2" },
    { id = "noBinding" },
} })
check("skipsUnassignedAndIncompleteHotkeys", same(m.hotkeys, { { id = "toggleScratchpad.1", binding = "Hyper+S" },
    { id = "undo", binding = "Option+Command+Z" }, { id = "redo", binding = "Option+Shift+Command+Z" } }))

m = cheatsheet.model({ hotkeys = {
    { binding = "Hyper+Minus", id = "resizeContainerPrimarySpan.shrink", modeKey = "H" },
    { binding = "Unassigned", id = "cycleSizeBackward", modeKey = "Shift+R" },
    { binding = "Hyper+B", id = "balanceSizes" },
} })
check("readsModeKeysEvenWithoutBinding: modeKeys", same(m.modeKeys, {
    { id = "resizeContainerPrimarySpan.shrink", binding = "H" },
    { id = "cycleSizeBackward", binding = "Shift+R" },
}))
check("readsModeKeysEvenWithoutBinding: hotkeys", #m.hotkeys == 4 and m.hotkeys[1].id == "resizeContainerPrimarySpan.shrink"
    and m.hotkeys[2].id == "balanceSizes")

m = cheatsheet.model({ windowSwitcher = { enabled = true, commandTab = "remembered", optionTab = "disabled" } })
check("windowSwitcherShortcutsFollowItsSettings", same(m.switcher, { { id = "windowSwitcher.remembered", binding = "Command+Tab" } })
    and #m.hotkeys == 2)

m = cheatsheet.model({ windowSwitcher = { enabled = true } })
check("windowSwitcherDefaults", same(m.switcher, {
    { id = "windowSwitcher.activeWorkspace", binding = "Command+Tab" },
    { id = "windowSwitcher.allWorkspaces", binding = "Option+Tab" },
}))
m = cheatsheet.model({ windowSwitcher = { commandTab = "allWorkspaces" } })
check("windowSwitcherDisabled", #m.switcher == 0)

-- parsesFixture (workspaces part), with bundle ids for apps.
m = cheatsheet.model({
    workspaces = {
        { name = "1", displayName = "Code",
            monitorAssignment = { type = "specificDisplay", output = { name = "Built-in Retina Display" } } },
        { name = "2", monitorAssignment = { type = "main" } },
        { name = "3" },
    },
    appRules = {
        { bundleId = "com.example.editor", assignToWorkspace = "1" },
        { bundleId = "com.example.terminal", assignToWorkspace = "1" },
        { bundleId = "com.example.editor", assignToWorkspace = "1", minWidth = 800 },
        { bundleId = "com.example.browser", assignToWorkspace = "2" },
        { bundleId = "com.apple.calculator", layout = "float" },
        { bundleId = "com.example.gone", assignToWorkspace = "9" },
    },
})
check("parsesFixture: workspaces", same(m.workspaces, {
    { name = "1", displayName = "Code", display = "Built-in Retina Display", apps = { "com.example.editor", "com.example.terminal" } },
    { name = "2", displayName = "", display = "main", apps = { "com.example.browser" } },
    { name = "3", displayName = "", display = "", apps = {} },
}))
check("parsesFixture: floating", same(m.floating, { "com.apple.calculator" }))

m = cheatsheet.model({ appRules = {
    { bundleId = "a", layout = "float" }, { bundleId = "a", layout = "float", titleSubstring = "x" },
} })
check("listsEachFloatingAppOnce", same(m.floating, { "a" }))

local p = cheatsheet.payload({ hotkeys = { { binding = "Hyper+S", id = "a" } } })
local mouse = cheatsheet.mouse({ gestures = { mouseMoveModifier = "controlOption", mouseResizeModifier = "commandShift",
    scrollModifierKey = "controlOptionCommandShift" } })
check("mouse: all three", same(mouse, {
    { id = "signpost.mouseMove", binding = "Control+Option+Drag" },
    { id = "signpost.mouseResize", binding = "Command+Shift+Right Drag" },
    { id = "signpost.mouseScroll", binding = "Control+Option+Command+Shift+Scroll" },
}))
check("mouse: defaults are scroll only", same(cheatsheet.mouse({}), { { id = "signpost.mouseScroll", binding = "Option+Shift+Scroll" } }))
check("mouse: off and scroll disabled", #cheatsheet.mouse({ gestures = { mouseMoveModifier = "off", scrollEnabled = false } }) == 0)
check("mouse: unknown chord", cheatsheet.chordModifiers("optionHyper") == nil and cheatsheet.chordModifiers(42) == nil
    and cheatsheet.chordModifiers("optionOption") == nil)
check("payload is JSON", p == '{"floating":[],"hotkeys":[{"binding":"Hyper+S","id":"a"},{"binding":"Option+Command+Z","id":"undo"},{"binding":"Option+Shift+Command+Z","id":"redo"}],"hyper":"Control+Option+Command","modeKeys":[],"mouse":[{"binding":"Option+Shift+Scroll","id":"signpost.mouseScroll"}],"switcher":[],"workspaces":[]}', p)

-- Float rules (TileCue's floatRules): only a rule that floats every window, and isn't contested by
-- another layout for the same app, lists the app as always floating.
m = cheatsheet.model({ appRules = {
    { bundleId = "com.apple.finder", layout = "float", titleRegex = " Info$" },
    { bundleId = "mixed", layout = "float" }, { bundleId = "mixed", layout = "tile", axSubrole = "AXStandardWindow" },
    { bundleId = "calc", layout = "float" },
} })
check("narrowedOrContestedFloatRulesMayApply", same(m.floating, { "calc" }), table.concat(m.floating, ","))
local all = cheatsheet.floatRules({
    { bundleId = "com.apple.finder", layout = "float", titleSubstring = "Info" },
    { bundleId = "calc", layout = "float" },
})
check("floatRules", all.calc == true and all["com.apple.finder"] == nil)

-- The sheet's own key, which init.luau binds itself.
m = cheatsheet.model({}, { sheetHotkey = "Hyper+Slash" })
check("sheet key in the model", m.sheetHotkey == "Hyper+Slash", m.sheetHotkey)

-- Sheet prefs from setup() go along as they are.
m = cheatsheet.model({}, { prefs = { hide = { "x" } } })
check("prefs in the model", m.prefs ~= nil and m.prefs.hide[1] == "x")

-- Publishing: chunks of at most `size` bytes, never splitting a UTF-8 character, that join back.
local text = string.rep("ab·", 3000) -- "·" is 2 bytes
local chunks = cheatsheet.chunks(text, 4000)
check("chunks: sizes", #chunks >= 3)
local okSizes, okUtf8 = true, true
for _, c in chunks do
    if #c > 4000 then okSizes = false end
    if utf8.len(c) == nil then okUtf8 = false end
end
check("chunks: at most size", okSizes)
check("chunks: valid UTF-8", okUtf8)
check("chunks: join back", table.concat(chunks) == text)
check("chunks: empty text", #cheatsheet.chunks("", 4000) == 1 and cheatsheet.chunks("", 4000)[1] == "")

check("version: ASCII stamp", string.match(cheatsheet.version("a·b"), "^%d+%-%x+$") ~= nil, cheatsheet.version("a·b"))
check("version: changes with payload", cheatsheet.version("ab") ~= cheatsheet.version("ba"))

-- Installed apps: the sheet leaves out apps that aren't installed (setup.luau asks Spotlight).
local appSettings = {
    workspaces = { { name = "1" } },
    appRules = {
        { bundleId = "com.a", assignToWorkspace = "1" },
        { bundleId = "com.gone", assignToWorkspace = "1" },
        { bundleId = "com.float", layout = "float" },
        { bundleId = "com.gonefloat", layout = "float" },
        { bundleId = "com.a", layout = "tile" },
    },
}
check("appIds: unique rule bundles", table.concat(cheatsheet.appIds(appSettings), ",") == "com.a,com.gone,com.float,com.gonefloat",
    table.concat(cheatsheet.appIds(appSettings), ","))
local installed = { ["com.a"] = true, ["com.float"] = true }
m = cheatsheet.model(appSettings, { installed = installed })
check("installed: workspace apps filtered", table.concat(m.workspaces[1].apps, ",") == "com.a", table.concat(m.workspaces[1].apps, ","))
check("installed: floating filtered", table.concat(m.floating, ",") == "com.float", table.concat(m.floating, ","))
m = cheatsheet.model(appSettings, {})
check("installed unknown: keep all", #m.workspaces[1].apps == 2 and #m.floating == 2)

check("spotlight query", cheatsheet.spotlightQuery({ "com.a", "com.b" })
    == 'kMDItemCFBundleIdentifier == "com.a"c || kMDItemCFBundleIdentifier == "com.b"c',
    cheatsheet.spotlightQuery({ "com.a", "com.b" }))
check("spotlight query skips unsafe ids", cheatsheet.spotlightQuery({ 'x" || y', "a\\b", "com.ok" })
    == 'kMDItemCFBundleIdentifier == "com.ok"c', cheatsheet.spotlightQuery({ 'x" || y', "com.ok" }))
check("spotlight query: nothing to ask", cheatsheet.spotlightQuery({}) == nil)

local out = "/Applications/Safari.app   kMDItemCFBundleIdentifier = com.apple.Safari\n"
    .. "/Applications/My App = x.app   kMDItemCFBundleIdentifier = com.my.app\n"
    .. "/Applications/Odd.app   kMDItemCFBundleIdentifier = (null)\n"
local set = cheatsheet.installedFrom(out)
check("installedFrom: ids", set ~= nil and set["com.apple.safari"] == true and set["com.my.app"] == true)
check("installedFrom: skips (null)", set ~= nil and set["(null)"] == nil)
check("installedFrom: nothing found means unknown", cheatsheet.installedFrom("") == nil)

-- Key names and Signpost's own keys.
check("keyName: slash", cheatsheet.keyName("/") == "Slash")
check("keyName: letter upper-cased", cheatsheet.keyName("i") == "I")
check("keyName: named key kept", cheatsheet.keyName("Space") == "Space")
local sheetKey = cheatsheet.sheetKey(nil)
check("sheetKey: default", sheetKey.key == "/" and sheetKey.binding == "Hyper+Slash", sheetKey.binding)
sheetKey = cheatsheet.sheetKey("w")
check("sheetKey: custom", sheetKey.key == "W" and sheetKey.binding == "Hyper+W", sheetKey.binding)

-- Clashes with settings.luau hotkeys, written as Hyper+ or as the Hyper modifiers.
local clashSettings = { hotkeys = {
    { id = "a", binding = "Hyper+I" },
    { id = "b", binding = "control+option+command+slash" },
    { id = "c", binding = "Unassigned" },
} }
check("clash: Hyper form", cheatsheet.clash(clashSettings, "Control+Option+Command", "Hyper+I") == "a")
check("clash: modifier form, any case", cheatsheet.clash(clashSettings, "Control+Option+Command", "Hyper+Slash") == "b")
check("clash: none", cheatsheet.clash(clashSettings, "Control+Option+Command", "Hyper+W") == nil)
check("clash: no hotkeys", cheatsheet.clash({}, "Control+Option+Command", "Hyper+I") == nil)
check("clash: modifiers in another order",
    cheatsheet.clash({ hotkeys = { { id = "d", binding = "Command+Control+Option+G" } } }, "Control+Option+Command", "Hyper+G") == "d")
check("clash: aliases and a raw key",
    cheatsheet.clash({ hotkeys = { { id = "e", binding = "cmd+alt+ctrl+/" } } }, "Control+Option+Command", "Hyper+Slash") == "e")
check("clash: fewer modifiers isn't Hyper",
    cheatsheet.clash({ hotkeys = { { id = "f", binding = "Control+Option+G" } } }, "Control+Option+Command", "Hyper+G") == nil)
check("normalBinding: same chord, same text",
    cheatsheet.normalBinding("Hyper+I", "Control+Option+Command") == cheatsheet.normalBinding("option+command+control+i", "Control+Option+Command"))

-- palette.* and overview.* work only inside the command palette and Overview: not on the sheet,
-- no clash with Signpost's key, and (as in OmniWM) no chord taken from undo.
local localOnly = { hotkeys = {
    { id = "palette.applicationActions", binding = "Default" },
    { id = "palette.nextResult", binding = "Hyper+Slash" },
    { id = "overview.closeSelection", binding = "Option+Command+Z" },
    { id = "openCommandPalette.windows", binding = "Hyper+W" },
} }
local listed: { string } = {}
for _, h in cheatsheet.model(localOnly).hotkeys do table.insert(listed, h.id) end
check("local shortcuts: left off the sheet", table.concat(listed, ",") == "openCommandPalette.windows,undo,redo",
    table.concat(listed, ","))
check("local shortcuts: no clash", cheatsheet.clash(localOnly, "Control+Option+Command", "Hyper+Slash") == nil)
check("local shortcuts: a global palette key still clashes",
    cheatsheet.clash(localOnly, "Control+Option+Command", "Hyper+W") == "openCommandPalette.windows")

-- Bundle ids match without regard to case (Spotlight query and filter).
check("spotlight query ignores case", string.find(cheatsheet.spotlightQuery({ "com.a" }) or "", '"com.a"c', 1, true) ~= nil,
    cheatsheet.spotlightQuery({ "com.a" }))
local upper = { workspaces = { { name = "1" } }, appRules = { { bundleId = "COM.A", assignToWorkspace = "1" } } }
local found = cheatsheet.installedFrom("/x.app   kMDItemCFBundleIdentifier = com.a\n")
m = cheatsheet.model(upper, { installed = found })
check("installed: case-insensitive", #m.workspaces[1].apps == 1)

-- Shell vars left over from a bigger payload.
check("staleVars: tail", table.concat(cheatsheet.staleVars(3, 5), ",") == "signpost.sheet.4,signpost.sheet.5")
check("staleVars: none", #cheatsheet.staleVars(3, 3) == 0 and #cheatsheet.staleVars(3, nil) == 0)
check("staleVars: all", table.concat(cheatsheet.staleVars(0, 1), ",") == "signpost.sheet.1")

-- OmniWM 0.9 binds undo and redo by default when settings.luau has no entry for them
-- (HotkeyBindingRegistry.resolve); the sheet lists them the same way.
local function find(list: { any }, id: string): any?
    for _, h in list do
        if h.id == id then return h end
    end
    return nil
end
m = cheatsheet.model({})
check("filled: undo when missing", find(m.hotkeys, "undo") ~= nil and find(m.hotkeys, "undo").binding == "Option+Command+Z")
check("filled: redo when missing", find(m.hotkeys, "redo") ~= nil
    and find(m.hotkeys, "redo").binding == "Option+Shift+Command+Z")
m = cheatsheet.model({ hotkeys = { { id = "undo", binding = "Unassigned" }, { id = "redo", binding = "Hyper+Y" } } })
check("filled: an entry, even Unassigned, wins", find(m.hotkeys, "undo") == nil and find(m.hotkeys, "redo").binding == "Hyper+Y")
m = cheatsheet.model({ hotkeys = { { id = "closeFocusedWindow", binding = "Command+Option+Z" } } })
check("filled: not when the file uses the chord", find(m.hotkeys, "undo") == nil and find(m.hotkeys, "redo") ~= nil)
m = cheatsheet.model({ general = { hyperKeyModifiers = "Option+Command" }, hotkeys = { { id = "x", binding = "Hyper+Z" } } })
check("filled: clash through Hyper", find(m.hotkeys, "undo") == nil)
m = cheatsheet.model({ hotkeys = { { id = "x", binding = "Unassigned" } } })
check("filled: Unassigned takes no chord", find(m.hotkeys, "undo") ~= nil)


-- Two Hypers: Signpost's binding with its own, settings.luau's with the one it names.
local twoHypers = { hotkeys = { { id = "toggleFloat", binding = "Hyper+I" } } }
check("clash: Hyper means different chords", cheatsheet.clash(twoHypers, "Control+Option", "Hyper+I", "Control+Option+Command") == nil)
check("clash: same chord spelled two ways", cheatsheet.clash({ hotkeys = { { id = "x", binding = "Control+Option+I" } } },
    "Control+Option", "Hyper+I", "Control+Option+Command") == "x")
check("shownBinding: same Hyper", cheatsheet.shownBinding("Hyper+I", "Option+Control+Command", "Control+Option+Command") == "Hyper+I")
check("shownBinding: own Hyper", cheatsheet.shownBinding("Hyper+Slash", "Control+Option", "Control+Option+Command") == "Control+Option+Slash")
check("settingsHyper: default and checked", cheatsheet.settingsHyper({}) == "Control+Option+Command"
    and cheatsheet.settingsHyper({ general = { hyperKeyModifiers = 5 } }) == "Control+Option+Command"
    and cheatsheet.settingsHyper({ general = { hyperKeyModifiers = "Control+Option" } }) == "Control+Option")

-- The widget can't require this file, so it keeps its own copies: they must stay the same.
local search = require("../shell/widgets/signpost/sheet/search")
check("default Hyper: same in the widget", cheatsheet.DEFAULT_HYPER == search.DEFAULT_HYPER, search.DEFAULT_HYPER)
check("modifier aliases: same in the widget", same(cheatsheet.MODIFIER_ALIASES, search.MODIFIER_ALIASES))

-- Apps Spotlight didn't list get a second look in the app folders.
local listed = { ["com.a"] = true }
local un = cheatsheet.unlisted({ "com.A", "com.b" }, listed)
check("unlisted: only what's missing, case ignored", #un == 1 and un[1] == "com.b", #un)
local scanned = cheatsheet.idsFrom("com.apple.Safari\n  us.zoom.xos \n\nnot an id!\n")
check("idsFrom: lower-cased ids", scanned ~= nil and scanned["com.apple.safari"] and scanned["us.zoom.xos"] and not scanned["not"])
check("idsFrom: nothing found is unknown", cheatsheet.idsFrom("") == nil)
local argv = cheatsheet.appScanArgv()
check("appScanArgv: sh over the app folders", argv[1] == "/bin/sh" and string.find(argv[3], '"/System/Applications"/*/*.app', 1, true) ~= nil
    and string.find(argv[3], '"$HOME/Applications"/*.app', 1, true) ~= nil, argv[3])
local _, plutils = string.gsub(argv[3], "plutil", "")
check("appScanArgv: one plutil for every app", plutils == 1, argv[3])

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: cheatsheet")
