--!strict
-- The sheet's model and its search (port of TileCue's SheetModel.swift and SheetSearch.swift).
-- A query is split into terms that must all match. Shortcuts match by group, action or key, where a
-- collapsed series ("Hyper 1–9") matches each of its keys on their own ("hyper+2"); workspaces match
-- by name, monitor or app.
--
-- Patterns here use explicit byte ranges, never %a/%u/%s/%w: in OmniWM's locale those classes also
-- match UTF-8 bytes, which corrupts glyphs like ⇧ and ⌘.

local groups = require("./groups")
local catalog = require("./catalog")

local search = {}

-- OmniWM's Hyper when the payload names none, and the modifier spellings a query may use. The
-- config half (cheatsheet.luau) keeps its own copies; tests/cheatsheet.test.luau checks they match.
search.DEFAULT_HYPER = "Control+Option+Command"
local MODIFIER_ALIASES: { [string]: string } = { cmd = "command", ctrl = "control", opt = "option", alt = "option" }
search.MODIFIER_ALIASES = MODIFIER_ALIASES

export type Model = { groups: { any }, workspaces: { any }, floating: { string }, hyperGlyphs: string }

-- Everything the sheet shows, from the published payload (cheatsheet.luau) and the widget options.
-- options: { hide, labels, hotkey, showWorkspaces, showFloating }
-- The payload names the sheet's real shortcut; options.hotkey is only a fallback.
local function withHotkey(options: any, hotkey: string?): any
    if not hotkey then return options end
    local copy = table.clone(options)
    copy.hotkey = hotkey
    return copy
end

function search.make(data: any, options: any): Model
    local hotkeys = table.clone(data.hotkeys or {})
    for _, s in data.switcher or {} do
        table.insert(hotkeys, s)
    end
    for _, s in data.mouse or {} do
        table.insert(hotkeys, s)
    end
    local workspaces = {}
    if options.showWorkspaces ~= false then
        for _, w in data.workspaces or {} do
            if #(w.apps or {}) > 0 then table.insert(workspaces, w) end
        end
    end
    return {
        groups = groups.build(hotkeys, data.modeKeys or {}, withHotkey(options, data.sheetHotkey)),
        workspaces = workspaces,
        floating = if options.showFloating ~= false then data.floating or {} else {},
        hyperGlyphs = groups.modifierGlyphs(data.hyper or search.DEFAULT_HYPER),
    }
end

-- Groups with rows for the other layout marked `inactive` (copies; the input is untouched).
-- With no layout known, the groups themselves.
function search.forLayout(gs: { any }, layout: string?): { any }
    if layout ~= "niri" and layout ~= "dwindle" then return gs end
    local out = {}
    for _, g in gs do
        local rows = {}
        for _, r in g.rows do
            local only = catalog.layoutOf(r.actionID or "")
            if only and only ~= layout then
                local copy = table.clone(r)
                copy.inactive = true
                table.insert(rows, copy)
            else
                table.insert(rows, r)
            end
        end
        table.insert(out, { title = g.title, rows = rows })
    end
    return out
end

-- Case and accent folding. Luau has no Unicode folding: ASCII lower-case, accented Latin letters
-- (Latin-1 and Latin Extended-A: á ü ñ ç, č ć š ž đ ł ő …) to their plain letter, and Greek
-- and Cyrillic capitals to lower case.
local ACCENTS: { [string]: string } = {}
for plain, accented in {
    a = "áàâäãåāăąÁÀÂÄÃÅĀĂĄ", c = "çćĉċčÇĆĈĊČ", d = "ďđĎĐ", e = "éèêëēĕėęěÉÈÊËĒĔĖĘĚ",
    g = "ĝğġģĜĞĠĢ", h = "ĥħĤĦ", i = "íìîïĩīĭįıÍÌÎÏĨĪĬĮİ", j = "ĵĴ", k = "ķĶ", l = "ĺļľŀłĹĻĽĿŁ",
    n = "ñńņňÑŃŅŇ", o = "óòôöõøōŏőÓÒÔÖÕØŌŎŐ", r = "ŕŗřŔŖŘ", s = "śŝşšŚŜŞŠ", t = "ţťŧŢŤŦ",
    u = "úùûüũūŭůűųÚÙÛÜŨŪŬŮŰŲ", w = "ŵŴ", y = "ýÿŷÝŶŸ", z = "źżžŹŻŽ",
} :: { [string]: string } do
    for ch in string.gmatch(accented, utf8.charpattern) do
        ACCENTS[ch] = plain
    end
end

-- A two-byte capital (Greek Α–Ϋ, Cyrillic Ѐ–Я) in lower case; anything else as it is.
local function lowerTwoByte(ch: string): string
    local c = utf8.codepoint(ch)
    if c >= 0x391 and c <= 0x3AB and c ~= 0x3A2 then return utf8.char(c + 0x20) end
    if c >= 0x410 and c <= 0x42F then return utf8.char(c + 0x20) end
    if c >= 0x400 and c <= 0x40F then return utf8.char(c + 0x50) end
    return ch
end

function search.fold(value: string): string
    local out = string.gsub(value, "[\192-\223][\128-\191]", function(ch: string): string
        return ACCENTS[ch] or lowerTwoByte(ch)
    end)
    return (string.gsub(out, "[A-Z]", string.lower))
end

local function chars(s: string): { string }
    local out: { string } = {}
    for ch in string.gmatch(s, utf8.charpattern) do
        table.insert(out, ch)
    end
    return out
end

local function length(s: string): number
    return utf8.len(s) or #s
end

-- A letter or digit, for splitting words: ASCII, Latin-1/Extended letters, and other scripts;
-- symbols (arrows, ⌘, ⇧, –) separate words.
local function isWordChar(ch: string): boolean
    local c = utf8.codepoint(ch)
    return (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122)
        or (c >= 0xC0 and c <= 0x24F and c ~= 0xD7 and c ~= 0xF7) or (c >= 0x370 and c < 0x2000)
end

type Text = { text: string, words: { [string]: boolean } }

local function text(value: string): Text
    local words: { [string]: boolean } = {}
    -- Fast path: runs of ASCII letters/digits; only runs with UTF-8 bytes are split char by char.
    for run in string.gmatch(value, "[0-9A-Za-z\128-\255]+") do
        if not string.find(run, "[\128-\255]") then
            words[run] = true
        else
            local word = ""
            for _, ch in chars(run) do
                if isWordChar(ch) then
                    word ..= ch
                else
                    if word ~= "" then words[word] = true end
                    word = ""
                end
            end
            if word ~= "" then words[word] = true end
        end
    end
    return { text = value, words = words }
end

-- Single-character terms match whole words; longer ones match anywhere.
local function textMatches(t: Text, term: string): boolean
    if length(term) == 1 then
        return t.words[term] == true
    end
    return string.find(t.text, term, 1, true) ~= nil
end

-- A loose match, for a query nothing matches as typed: the term's letters in order, from the
-- start of a word, skipping letters and words between them ("cntr" finds "center", "fl win"
-- finds "float window"). Terms of one character never match loosely.
local function looseMatches(t: Text, term: string): boolean
    local want = chars(term)
    if #want < 2 then return false end
    local s = t.text
    local start = 1
    while true do
        local at = string.find(s, want[1], start, true)
        if not at then return false end
        local before = if at > 1 then string.byte(s, at - 1) else nil
        -- A word starts after a space or other ASCII symbol (folded text has no capitals).
        if before == nil or (before < 128 and not string.match(string.char(before), "[0-9a-z]")) then
            local pos = at + #want[1]
            local ok = true
            for i = 2, #want do
                local found = string.find(s, want[i], pos, true)
                if not found then
                    ok = false
                    break
                end
                pos = found + #want[i]
            end
            if ok then return true end
        end
        start = at + 1
    end
end

local GLYPH_NAMES: { [string]: string } = {}
for name, glyph in groups.glyphs do
    if GLYPH_NAMES[glyph] == nil or name < GLYPH_NAMES[glyph] then
        GLYPH_NAMES[glyph] = name
    end
end
local SEPARATE = { ["⌃"] = true, ["⌥"] = true, ["⇧"] = true, ["⌘"] = true, ["←"] = true, ["↓"] = true, ["↑"] = true, ["→"] = true }
local ARROWS = { ["←"] = true, ["↓"] = true, ["↑"] = true, ["→"] = true }

-- Query terms: folded, split on spaces and "+", with modifier and arrow glyphs pulled apart so a
-- pasted "⌘⇧K" becomes three terms. A typed "-" means the Minus key, shown as "−".
function search.terms(value: string): { string }
    local separated = string.gsub(value, utf8.charpattern, function(ch: string): string
        return if SEPARATE[ch] then " " .. ch .. " " else ch
    end)
    local out: { string } = {}
    for term in string.gmatch(search.fold(separated), "[^ \t\n\r\f\v+]+") do
        table.insert(out, if term == "-" then "−" else term)
    end
    return out
end

-- `terms` with a complete set of Hyper's modifier glyphs replaced by "hyper"; nil otherwise.
local function hyperReading(terms: { string }, hyperGlyphs: string): { string }?
    local glyphs = chars(hyperGlyphs)
    if #glyphs <= 1 then return nil end
    local first: number? = nil
    for i, term in terms do
        if table.find(glyphs, term) then
            first = i
            break
        end
    end
    if not first then return nil end
    local rest = table.clone(terms)
    for _, glyph in glyphs do
        local index = table.find(rest, glyph)
        if not index then return nil end
        table.remove(rest, index)
    end
    table.insert(rest, math.min(first, #rest + 1), "hyper")
    return rest
end

-- "1–3" -> 1, 2, 3; "H/J/K/L" -> H, J, K, L; "←→" -> ←, →; anything else as is.
function search.keysIn(key: string): { string }
    local ends = string.split(key, "–")
    if #ends == 2 then
        local first = if string.match(ends[1], "^[0-9]+$") then tonumber(ends[1]) else nil
        local last = if string.match(ends[2], "^[0-9]+$") then tonumber(ends[2]) else nil
        if first and last and first <= last and last - first < 100 then
            local out: { string } = {}
            for n = first, last do
                table.insert(out, tostring(n))
            end
            return out
        end
    end
    if length(key) > 1 and string.find(key, "/", 1, true) then
        local out: { string } = {}
        for _, part in string.split(key, "/") do
            if part ~= "" then table.insert(out, part) end
        end
        return out
    end
    if length(key) > 1 then
        local list = chars(key)
        local allArrows = true
        for _, ch in list do
            if not ARROWS[ch] then allArrows = false end
        end
        if allArrows then return list end
    end
    return { key }
end

-- A cap's own terms plus its name's: "⇧" -> ⇧, shift; "←" -> ←, left, arrow; "Hyper" -> hyper.
function search.names(cap: string): { string }
    local out = search.terms(cap)
    local name = GLYPH_NAMES[cap]
    if name then
        for _, t in search.terms(name) do
            table.insert(out, t)
        end
    end
    return out
end

type KeyBinding = { terms: { string }, modifiers: { { string } } }

-- Each single binding a row stands for: "Hyper ⇧ 1–3" gives one per number.
local function bindings(row: any): { KeyBinding }
    local modifiers: { { string } } = {}
    local modTerms: { string } = {}
    for _, m in row.modifiers do
        local n = search.names(m)
        table.insert(modifiers, n)
        for _, t in n do
            table.insert(modTerms, t)
        end
    end
    local series = row.seriesKeys or { row.key }
    local keys = if #series == 1 and series[1] == row.key then search.keysIn(row.key) else series
    local out: { KeyBinding } = {}
    for _, key in keys do
        local terms = table.clone(modTerms)
        for _, t in search.names(key) do
            table.insert(terms, t)
        end
        table.insert(out, { terms = terms, modifiers = modifiers })
    end
    return out
end

local function keyMatches(term: string, keys: { string }, allowsPrefix: boolean): boolean
    if table.find(keys, MODIFIER_ALIASES[term] or term) then return true end
    -- A single character is usually a key name ("h"), so only longer terms match by prefix.
    if not allowsPrefix or length(term) <= 1 then return false end
    for _, k in keys do
        if string.sub(k, 1, #term) == term then return true end
    end
    for alias, full in MODIFIER_ALIASES do
        if string.sub(alias, 1, #term) == term and table.find(keys, full) then return true end
    end
    return false
end

local function matches(terms: { string }, binding: KeyBinding, label: Text?): boolean
    for i, term in terms do
        if not (keyMatches(term, binding.terms, i == #terms) or (label ~= nil and textMatches(label, term))) then
            return false
        end
    end
    return true
end

-- The terms name each of the binding's modifiers, so "hyper+2" isn't taken for Hyper ⇧ 2.
local function namesEveryModifier(binding: KeyBinding, terms: { string }): boolean
    for _, modifier in binding.modifiers do
        local named = false
        for i, term in terms do
            if keyMatches(term, modifier, i == #terms) then
                named = true
                break
            end
        end
        if not named then return false end
    end
    return true
end

-- Per-row search text, kept while the model's rows live (the model changes only with the data).
local labelCache: { [any]: Text } = setmetatable({}, { __mode = "k" }) :: any
local bindingCache: { [any]: { KeyBinding } } = setmetatable({}, { __mode = "k" }) :: any

-- Rows whose label, group or keys match every term. The last term also matches key names by
-- prefix, so results stay put while a key name ("hyp…", "shi…") is being typed. With `loose`,
-- a term may also match the label loosely (looseMatches).
function search.groups(model: Model, query: string, loose: boolean?): { any }
    local terms = search.terms(query)
    if #terms == 0 then return model.groups end
    -- "hyper+2" names a chord: match keys only, and only bindings whose every modifier it names.
    local isChord = string.find(query, "+", 1, true) ~= nil
    local readings = { terms }
    local hyper = hyperReading(terms, model.hyperGlyphs)
    if hyper then table.insert(readings, hyper) end

    local out = {}
    for _, group in model.groups do
        local rows = {}
        for _, row in group.rows do
            local label = labelCache[row]
            if not label then
                label = text(search.fold(group.title .. " " .. row.action))
                labelCache[row] = label
            end
            local keep = false
            if not isChord then
                keep = true
                for _, term in terms do
                    if not (textMatches(label, term) or (loose and looseMatches(label, term))) then
                        keep = false
                        break
                    end
                end
            end
            if not keep then
                local list = bindingCache[row]
                if not list then
                    list = bindings(row)
                    bindingCache[row] = list
                end
                for _, reading in readings do
                    for _, binding in list do
                        if matches(reading, binding, if isChord then nil else label)
                            and (not isChord or namesEveryModifier(binding, reading)) then
                            keep = true
                            break
                        end
                    end
                    if keep then break end
                end
            end
            if keep then table.insert(rows, row) end
        end
        if #rows > 0 then
            table.insert(out, { title = group.title, rows = rows })
        end
    end
    return out
end

local function allMatch(terms: { string }, t: Text, loose: boolean?): boolean
    for _, term in terms do
        if not (textMatches(t, term) or (loose and looseMatches(t, term))) then return false end
    end
    return true
end

-- Workspaces whose name, display name, monitor or apps match every term; "workspaces" (the
-- card's title) matches them all.
function search.workspaces(model: Model, query: string, loose: boolean?): { any }
    local terms = search.terms(query)
    if #terms == 0 then return model.workspaces end
    if string.find(query, "+", 1, true) then return {} end
    local out = {}
    for _, w in model.workspaces do
        local fields = { "Workspaces", w.name, w.displayName or "", w.display or "" }
        for _, app in w.apps or {} do
            table.insert(fields, app)
        end
        if allMatch(terms, text(search.fold(table.concat(fields, " "))), loose) then
            table.insert(out, w)
        end
    end
    return out
end

-- Always-floating apps that match every term ("workspaces" names their card too).
function search.floating(model: Model, query: string, loose: boolean?): { string }
    local terms = search.terms(query)
    if #terms == 0 then return model.floating end
    if string.find(query, "+", 1, true) then return {} end
    local out: { string } = {}
    for _, app in model.floating do
        if allMatch(terms, text(search.fold("Workspaces " .. app)), loose) then
            table.insert(out, app)
        end
    end
    return out
end

-- This model with only what matches `query`; the same model for an empty query. When nothing
-- matches as typed, what matches loosely ("cntr col" for "Center column"), as the command
-- palette does; loose matches never crowd out direct ones.
function search.filter(model: Model, query: string): Model
    if #search.terms(query) == 0 then return model end
    local function pass(loose: boolean): Model
        return {
            groups = search.groups(model, query, loose),
            workspaces = search.workspaces(model, query, loose),
            floating = search.floating(model, query, loose),
            hyperGlyphs = model.hyperGlyphs,
        }
    end
    local direct = pass(false)
    if #direct.groups > 0 or #direct.workspaces > 0 or #direct.floating > 0 then return direct end
    return pass(true)
end

return search
