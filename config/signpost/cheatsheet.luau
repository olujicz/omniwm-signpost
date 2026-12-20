--!strict
-- Cheat-sheet data from settings.luau, published to the Signpost island (shell/widgets/signpost/sheet).
-- Same rules as TileCue's OmniWMSettings.swift; apps are bundle ids (the sheet shows icons).
-- Tested by tests/cheatsheet.test.luau.

local json = require("./json")

local cheatsheet = {}

export type Binding = { id: string, binding: string }
export type Workspace = { name: string, displayName: string, display: string, apps: { string } }
export type Model = {
    hyper: string,
    hotkeys: { Binding },
    switcher: { Binding },
    modeKeys: { Binding },
    mouse: { Binding },
    workspaces: { Workspace },
    floating: { string },
    sheetHotkey: string?,
    prefs: any?, -- the sheet's own options, checked by options.luau; the widget defaults what is missing
}

-- OmniWM's Hyper when settings.luau sets none. The widget (sheet/search.luau) keeps its own copy,
-- and of MODIFIER_ALIASES below; tests/cheatsheet.test.luau checks they match.
cheatsheet.DEFAULT_HYPER = "Control+Option+Command"
local DEFAULT_HYPER = cheatsheet.DEFAULT_HYPER
-- Hotkeys OmniWM binds even when settings.luau has no entry for them, as long as no chord in
-- the file uses their key. Matches OmniWM 0.9's HotkeyBindingRegistry.idsGivenTheirDefaultWhenMissing
-- and the defaults in ActionCatalog+Sizing.swift; every other missing id is unassigned.
local FILLED_WHEN_MISSING = { { "undo", "Option+Command+Z" }, { "redo", "Option+Shift+Command+Z" } }
local SWITCHER_DEFAULTS = { { "commandTab", "activeWorkspace", "Command+Tab" }, { "optionTab", "allWorkspaces", "Option+Tab" } }

-- What OmniWM calls a key in a binding: "/" is "Slash", "i" is "I"; named keys stay.
local KEY_NAMES: { [string]: string } = {
    ["/"] = "Slash", [";"] = "Semicolon", [","] = "Comma", ["."] = "Period", ["`"] = "Grave",
    ["-"] = "Minus", ["="] = "Equal", ["'"] = "Quote", ["["] = "LeftBracket", ["]"] = "RightBracket",
    ["\\"] = "Backslash",
}
local function trim(s: string): string
    return (string.gsub(s, "^[ \t\r\n]*(.-)[ \t\r\n]*$", "%1"))
end

-- Case folding for ASCII only: string.lower/upper would mangle UTF-8 bytes in OmniWM's locale.
local function lowerAscii(s: string): string
    return (string.gsub(s, "[A-Z]", string.lower))
end

function cheatsheet.keyName(key: string): string
    return KEY_NAMES[key] or (if #key == 1 then (string.gsub(key, "[a-z]", string.upper)) else key)
end

export type SignpostKey = { id: string, key: string, binding: string }

-- Shortcuts Signpost binds itself (not in settings.luau hotkeys): bound as hyper + key by
-- setup, listed on the sheet from here, so the two can't disagree. `keys` overrides the keys.
local SIGNPOST_KEYS: { { id: string, option: string, default: string? } } = {
    { id = "signpost.windowState", option = "windowState", default = "I" },
    { id = "signpost.cheatSheet", option = "cheatSheet", default = "/" },
    { id = "signpost.bring", option = "bring", default = "G" },
}

function cheatsheet.signpostKeys(keys: any?): { SignpostKey }
    local out: { SignpostKey } = {}
    for _, d in SIGNPOST_KEYS do
        local given = if type(keys) == "table" then keys[d.option] else nil
        local key: string? = if type(given) == "string" and given ~= "" then given else d.default
        if not key then continue end
        if #key == 1 then key = (string.gsub(key, "[a-z]", string.upper)) end
        table.insert(out, { id = d.id, key = key, binding = "Hyper+" .. cheatsheet.keyName(key) })
    end
    return out
end
cheatsheet.keys = cheatsheet.signpostKeys(nil)

-- The keymap chord for a Signpost key: "Control+Option+Command" + "I".
function cheatsheet.chord(hyper: string, key: string): string
    return hyper .. "+" .. key
end

local MODIFIER_ALIASES: { [string]: string } = { cmd = "command", ctrl = "control", opt = "option", alt = "option" }
cheatsheet.MODIFIER_ALIASES = MODIFIER_ALIASES

-- One spelling per chord, to compare bindings: Hyper becomes `hyper`'s modifiers, modifiers are
-- sorted and lower-case, and the key takes OmniWM's name ("/" -> "slash").
-- "Option+Control+Command+/" and "Hyper+Slash" give the same text.
function cheatsheet.normalBinding(binding: string, hyper: string): string
    local parts: { string } = {}
    for part in string.gmatch(binding, "[^+]+") do
        table.insert(parts, trim(part))
    end
    if #parts == 0 then return lowerAscii(binding) end
    local key = lowerAscii(cheatsheet.keyName(parts[#parts]))
    local set: { [string]: boolean } = {}
    local function add(m: string)
        m = lowerAscii(m)
        m = MODIFIER_ALIASES[m] or m
        if m == "hyper" then
            for h in string.gmatch(hyper, "[^+]+") do
                local name = lowerAscii(trim(h))
                set[MODIFIER_ALIASES[name] or name] = true
            end
        else
            set[m] = true
        end
    end
    for i = 1, #parts - 1 do
        add(parts[i])
    end
    local mods: { string } = {}
    for m in set do
        table.insert(mods, m)
    end
    table.sort(mods)
    table.insert(mods, key)
    return table.concat(mods, "+")
end

-- The settings.luau hotkey already on `binding` ("Hyper+I"), if any. Bindings there may spell
-- Hyper out as its modifiers, in any order and case. `hyper` is what Hyper means in `binding`
-- (Signpost's, setup{ hyper = … }); `settingsHyper` what it means in settings.luau (its
-- general.hyperKeyModifiers; `hyper` when not given).
function cheatsheet.clash(settings: any, hyper: string, binding: string, settingsHyper: string?): string?
    local want = cheatsheet.normalBinding(binding, hyper)
    for _, h in settings.hotkeys or {} do
        if type(h.binding) == "string" and type(h.id) == "string"
            and cheatsheet.normalBinding(h.binding, settingsHyper or hyper) == want then
            return h.id
        end
    end
    return nil
end

-- Shell var names of chunks a shorter payload no longer uses (old count -> new count).
function cheatsheet.staleVars(count: number, previous: number?): { string }
    local out: { string } = {}
    for i = count + 1, previous or count do
        table.insert(out, "signpost.sheet." .. i)
    end
    return out
end

-- App-rule keys that narrow a rule to some of an app's windows.
local MATCHERS = { "titleRegex", "titleSubstring", "titleContains", "titlePrefix", "appNameSubstring", "axRole", "axSubrole" }

-- Bundle ids whose float rule covers every window (`all`), and those whose rule may not (`some`):
-- it matches on a title or AX role, or another rule for the app sets its own layout.
function cheatsheet.floatRules(rules: { any }?): ({ [string]: boolean }, { [string]: boolean })
    local all: { [string]: boolean }, some: { [string]: boolean }, other: { [string]: boolean } = {}, {}, {}
    for _, r in rules or {} do
        local id, layout = r.bundleId, r.layout
        if type(id) ~= "string" or id == "" or type(layout) ~= "string" then continue end
        if layout ~= "float" then
            other[id] = true
        else
            local narrowed = false
            for _, key in MATCHERS do
                if r[key] ~= nil and r[key] ~= "" then narrowed = true end
            end
            if narrowed then some[id] = true else all[id] = true end
        end
    end
    for id in all do
        if other[id] then
            all[id] = nil
            some[id] = true
        end
    end
    return all, some
end

local function present(s: any): boolean
    return type(s) == "string" and s ~= "" and s ~= "Unassigned"
end

local function appendOnce(list: { string }, value: string)
    if not table.find(list, value) then
        table.insert(list, value)
    end
end

-- The FILLED_WHEN_MISSING hotkeys OmniWM binds for this file: those with no entry at all (an
-- "Unassigned" entry counts as one) whose chord no entry in the file already uses.
function cheatsheet.filledWhenMissing(settings: any, hyper: string): { Binding }
    local ids: { [string]: boolean } = {}
    local taken: { [string]: boolean } = {}
    for _, h in settings.hotkeys or {} do
        if type(h.id) == "string" then ids[h.id] = true end
        if present(h.binding) then taken[cheatsheet.normalBinding(h.binding, hyper)] = true end
    end
    local out: { Binding } = {}
    for _, f in FILLED_WHEN_MISSING do
        if not ids[f[1]] and not taken[cheatsheet.normalBinding(f[2], hyper)] then
            table.insert(out, { id = f[1], binding = f[2] })
        end
    end
    return out
end

-- What Hyper means in settings.luau: general.hyperKeyModifiers, else OmniWM's default.
function cheatsheet.settingsHyper(settings: any): string
    local general = if type(settings) == "table" and type(settings.general) == "table" then settings.general else {}
    local h = general.hyperKeyModifiers
    return if type(h) == "string" and h ~= "" then h else DEFAULT_HYPER
end

-- How the sheet lists Signpost's own `binding` ("Hyper+I"): as it is when Signpost's Hyper is
-- the one settings.luau uses (the sheet draws Hyper from that), else spelled out with
-- Signpost's modifiers ("Control+Option+I").
function cheatsheet.shownBinding(binding: string, hyper: string, settingsHyper: string): string
    if cheatsheet.normalBinding("Hyper+X", hyper) == cheatsheet.normalBinding("Hyper+X", settingsHyper) then
        return binding
    end
    return (string.gsub(binding, "^Hyper%+", function() return hyper .. "+" end))
end

-- OmniWM's modifier chord names ("controlOptionShift") as a binding's modifiers
-- ("Control+Option+Shift"); nil for "off" or anything it doesn't know.
local CHORD_MODIFIERS: { [string]: string } = { control = "Control", option = "Option", command = "Command", shift = "Shift" }
function cheatsheet.chordModifiers(chord: any): string?
    if type(chord) ~= "string" or chord == "" or chord == "off" then return nil end
    local parts: { string } = {}
    for word in string.gmatch(lowerAscii((string.gsub(chord, "[A-Z]", " %0"))), "[a-z]+") do
        local name: string? = CHORD_MODIFIERS[word]
        if not name or table.find(parts, name) then return nil end
        table.insert(parts, name)
    end
    return if #parts > 0 then table.concat(parts, "+") else nil
end

-- The mouse shortcuts gestures in settings.luau turn on, as bindings whose key is the mouse
-- action: drag to move a tiled window (gestures.mouseMoveModifier, off by default), right-drag
-- to resize one (mouseResizeModifier, off by default), and the wheel to scroll Niri columns
-- (scrollModifierKey, Option+Shift by default, unless scrollEnabled is false).
function cheatsheet.mouse(settings: any): { Binding }
    local g = if type(settings) == "table" and type(settings.gestures) == "table" then settings.gestures else {}
    local out: { Binding } = {}
    local function add(id: string, chord: any, key: string)
        local mods = cheatsheet.chordModifiers(chord)
        if mods then table.insert(out, { id = id, binding = mods .. "+" .. key }) end
    end
    add("signpost.mouseMove", g.mouseMoveModifier, "Drag")
    add("signpost.mouseResize", g.mouseResizeModifier, "Right Drag")
    if g.scrollEnabled ~= false then
        add("signpost.mouseScroll", if g.scrollModifierKey == nil then "optionShift" else g.scrollModifierKey, "Scroll")
    end
    return out
end

-- `extra`: { hotkeys = {Binding}, sheetHotkey = string, prefs = table, installed = {[id]: true}? }
-- from setup.luau. With `installed`, apps not in it are left off the Workspaces card.
function cheatsheet.model(settings: any, extra: any?): Model
    local m: Model = {
        hyper = cheatsheet.settingsHyper(settings),
        hotkeys = {},
        switcher = {},
        modeKeys = {},
        mouse = cheatsheet.mouse(settings),
        workspaces = {},
        floating = {},
        sheetHotkey = extra and extra.sheetHotkey,
        prefs = extra and extra.prefs,
    }

    for _, h in settings.hotkeys or {} do
        if type(h.id) ~= "string" then continue end
        if present(h.binding) then
            table.insert(m.hotkeys, { id = h.id, binding = h.binding })
        end
        if present(h.modeKey) then
            table.insert(m.modeKeys, { id = h.id, binding = h.modeKey })
        end
    end

    for _, f in cheatsheet.filledWhenMissing(settings, m.hyper) do
        table.insert(m.hotkeys, f)
    end

    for _, h in (extra and extra.hotkeys) or {} do
        table.insert(m.hotkeys, { id = h.id, binding = h.binding })
    end

    local ws = settings.windowSwitcher
    if ws and ws.enabled == true then
        for _, d in SWITCHER_DEFAULTS do
            local scope = ws[d[1]] or d[2]
            if scope ~= "disabled" then
                table.insert(m.switcher, { id = "windowSwitcher." .. scope, binding = d[3] })
            end
        end
    end

    local byName: { [string]: Workspace } = {}
    for _, w in settings.workspaces or {} do
        if type(w.name) ~= "string" then continue end
        local a = w.monitorAssignment
        local display = ""
        if a and a.type == "specificDisplay" then
            display = (a.output and a.output.name) or ""
        elseif a and type(a.type) == "string" then
            display = a.type
        end
        local entry: Workspace = { name = w.name, displayName = w.displayName or "", display = display, apps = {} }
        table.insert(m.workspaces, entry)
        byName[w.name] = entry
    end

    local installed: { [string]: boolean }? = extra and extra.installed
    local floatsAll = cheatsheet.floatRules(settings.appRules)
    for _, r in settings.appRules or {} do
        if type(r.bundleId) ~= "string" or r.bundleId == "" then continue end
        local target = r.assignToWorkspace and byName[r.assignToWorkspace]
        if installed and not installed[lowerAscii(r.bundleId)] then continue end
        if target then
            appendOnce(target.apps, r.bundleId)
        end
        if r.layout == "float" and floatsAll[r.bundleId] then
            appendOnce(m.floating, r.bundleId)
        end
    end

    return m
end

-- Every bundle id the app rules name, once each, in rule order.
function cheatsheet.appIds(settings: any): { string }
    local out: { string } = {}
    for _, r in settings.appRules or {} do
        if type(r.bundleId) == "string" and r.bundleId ~= "" then
            appendOnce(out, r.bundleId)
        end
    end
    return out
end

-- A Spotlight query matching apps with these bundle ids, ignoring case (the "c" suffix; mdfind). Ids that aren't plain
-- bundle ids are skipped, so nothing can break out of the quotes. Nil when none are left.
-- OmniWM refuses a launch argument over 4096 bytes: core checks the length against QUERY_MAX.
cheatsheet.QUERY_MAX = 4000
function cheatsheet.spotlightQuery(ids: { string }): string?
    local parts: { string } = {}
    for _, id in ids do
        if string.match(id, "^[A-Za-z0-9._-]+$") then
            table.insert(parts, 'kMDItemCFBundleIdentifier == "' .. id .. '"c')
        end
    end
    return if #parts > 0 then table.concat(parts, " || ") else nil
end

-- The bundle ids in `stdout`, one per line where `pattern` captures one, lower-cased (bundle ids
-- don't depend on case; app rules may spell them differently). Nil when it found none,
-- which means "unknown" (Spotlight off or still indexing), not "nothing installed".
local function idSet(stdout: string, pattern: string): { [string]: boolean }?
    local set: { [string]: boolean } = {}
    local any = false
    for line in string.gmatch(stdout, "[^\n]+") do
        local id = string.match(line, pattern)
        if id then
            set[lowerAscii(id)] = true
            any = true
        end
    end
    return if any then set else nil
end

-- The bundle ids in `mdfind -attr kMDItemCFBundleIdentifier` output (see idSet).
function cheatsheet.installedFrom(stdout: string): { [string]: boolean }?
    return idSet(stdout, "kMDItemCFBundleIdentifier = ([A-Za-z0-9._-]+)[ \t\r\n]*$")
end

-- The ids in `ids` that `installed` (from installedFrom) doesn't have. Spotlight's index can be
-- partial, so these get a second look in the app folders before they leave the sheet.
function cheatsheet.unlisted(ids: { string }, installed: { [string]: boolean }): { string }
    local out: { string } = {}
    for _, id in ids do
        if not installed[lowerAscii(id)] then table.insert(out, id) end
    end
    return out
end

-- The usual app folders, one level of subfolders included (/System/Applications/Utilities, a vendor's
-- folder). A program that prints the bundle id of every app there, one per line: one plutil for
-- all of them (it skips a file it can't read), not one for each app.
cheatsheet.APP_DIRS = { "/Applications", "/System/Applications", "$HOME/Applications" }
function cheatsheet.appScanArgv(): { string }
    local globs: { string } = {}
    for _, dir in cheatsheet.APP_DIRS do
        table.insert(globs, '"' .. dir .. '"/*.app')
        table.insert(globs, '"' .. dir .. '"/*/*.app')
    end
    for i, g in globs do globs[i] = g .. "/Contents/Info.plist" end
    return { "/bin/sh", "-c", "/usr/bin/plutil -extract CFBundleIdentifier raw -o - "
        .. table.concat(globs, " ") .. " 2>/dev/null; exit 0" }
end

-- The bundle ids in appScanArgv's output (see idSet).
function cheatsheet.idsFrom(stdout: string): { [string]: boolean }?
    return idSet(stdout, "^[ \t]*([A-Za-z0-9._-]+)[ \t\r]*$")
end

function cheatsheet.payload(settings: any, extra: any?): string
    return json.encode(cheatsheet.model(settings, extra))
end

-- Split `text` into pieces of at most `size` bytes, never inside a UTF-8 character.
-- Shell vars hold at most 4096 bytes each (Task 1 of the cheat-sheet plan).
function cheatsheet.chunks(text: string, size: number): { string }
    local out: { string } = {}
    local i = 1
    while i <= #text do
        local j = math.min(i + size - 1, #text)
        -- Back off while the next byte is a continuation byte (10xxxxxx).
        while j < #text and j > i do
            local b = string.byte(text, j + 1)
            if b < 0x80 or b >= 0xC0 then break end
            j -= 1
        end
        table.insert(out, string.sub(text, i, j))
        i = j + 1
    end
    if #out == 0 then
        table.insert(out, "")
    end
    return out
end

-- A short stamp that changes when the payload does (length + checksum), ASCII only.
function cheatsheet.version(text: string): string
    local h = 0
    for i = 1, #text do
        h = (h * 31 + string.byte(text, i)) % 2147483647
    end
    return string.format("%d-%x", #text, h)
end

return cheatsheet
