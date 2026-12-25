--!strict
-- Checks setup() options. A wrong type is dropped (the default applies) and described in
-- `problems`, which setup logs: a typo in init.luau must not stop the rest of it.
-- Tested by tests/options.test.luau.

local options = {}

-- The styles, in the order the palette lists them. The widget (colors.luau) keeps its own copy;
-- tests/shared.test.luau checks they match.
options.STYLES = { "glass", "solid" }

export type Keys = { cheatSheet: string? }
export type Options = {
    cheatSheet: boolean,
    columnMap: boolean,
    style: string?,
    hyper: string?,
    settings: any?,
    keys: Keys?,
    hide: { string }?,
    labels: { [string]: string }?,
}

local KNOWN = {
    cheatSheet = "boolean", columnMap = "boolean", style = "string", hyper = "string", settings = "table",
    keys = "table", hide = "table", labels = "table",
}
-- Options earlier versions had, removed since: unknown now, but the log says what took their place.
-- MIGRATION(drop in 0.7.0): two releases on, take out REMOVED, its use below and its tests.
local REMOVED = {
    notices = "gone in 0.6.0: Signpost no longer shows notices",
    bringHere = "gone in 0.6.0, with the notice it belonged to",
    positions = "gone in 0.6.0: the column map sits at the bottom, above the Dock",
    componentsOnHover = "gone in 0.5.0: Signpost no longer shows island components",
    updateCheck = "gone in 0.5.0: to update, pull your checkout and run install.sh",
    tint = "gone in 0.5.0: Signpost follows System Settings › Appearance › Liquid Glass",
    followAppearance = "gone in 0.5.0: Signpost follows your shell theme and macOS light and dark mode",
}

-- One key for keys = { … }: a single character other than "+" or a space, or a key name
-- (letters and digits, starting with a letter: "F5", "Space", "Slash"). Not a chord: Signpost
-- adds Hyper itself, so "Shift+G" would bind nothing.
function options.isKey(v: string): boolean
    if utf8.len(v) == 1 then return not string.find(v, "^[+ \t\r\n]$") end
    return string.match(v, "^[A-Za-z][A-Za-z0-9]*$") ~= nil
end

function options.normalize(raw: any): (Options, { string })
    local problems: { string } = {}
    local out: Options = { cheatSheet = true, columnMap = true }
    if raw == nil then return out, problems end
    if type(raw) ~= "table" then
        table.insert(problems, "options must be a table, got " .. type(raw))
        return out, problems
    end

    for name, value in raw do
        local want = KNOWN[name]
        if not want then
            local note = (REMOVED :: any)[name]
            table.insert(problems, "unknown option " .. tostring(name) .. if note then " (" .. note .. ")" else "")
        elseif name == "cheatSheet" and type(value) == "table" then
            -- MIGRATION(drop in 0.7.0): up to 0.5.0 it took a table of switches.
            table.insert(problems, "cheatSheet's switches are gone in 0.6.0: it is true or false, and a click or Return runs a row")
        elseif type(value) ~= want then
            table.insert(problems, string.format("%s must be a %s, got %s", tostring(name), want, type(value)))
        end
    end
    local function ok(name: string): boolean
        return type(raw[name]) == (KNOWN :: any)[name]
    end

    if ok("cheatSheet") then out.cheatSheet = raw.cheatSheet end
    if ok("columnMap") then out.columnMap = raw.columnMap end
    if ok("style") then
        if table.find(options.STYLES, raw.style) then
            out.style = raw.style
        else
            table.insert(problems, "style must be \"" .. table.concat(options.STYLES, "\" or \"") .. "\", got " .. raw.style)
        end
    end
    if ok("hyper") then out.hyper = raw.hyper end
    if ok("settings") then out.settings = raw.settings end

    if ok("hide") then
        local hide: { string } = {}
        for _, v in raw.hide do
            if type(v) == "string" then
                table.insert(hide, v)
            else
                table.insert(problems, "hide entries must be strings, got " .. type(v))
            end
        end
        out.hide = hide
    end
    if ok("labels") then
        local labels: { [string]: string } = {}
        for k, v in raw.labels do
            if type(k) == "string" and type(v) == "string" then
                labels[k] = v
            else
                table.insert(problems, "labels must map strings to strings: " .. tostring(k))
            end
        end
        out.labels = labels
    end
    if ok("keys") then
        local keys: Keys = {}
        for k, v in raw.keys do
            if k ~= "cheatSheet" then
                table.insert(problems, "unknown key " .. tostring(k) .. " (cheatSheet)")
            elseif type(v) ~= "string" or not options.isKey(v) then
                table.insert(problems, "keys." .. tostring(k) .. " must be one key, such as \"I\", \"/\" or \"F5\""
                    .. " (Signpost adds Hyper itself)")
            else
                keys.cheatSheet = v
            end
        end
        out.keys = keys
    end
    return out, problems
end

return options
