--!strict
-- Checks setup() options. A wrong type is dropped (the default applies) and described in
-- `problems`, which setup logs: a typo in init.luau must not stop the rest of it.
-- Tested by tests/options.test.luau.

local options = {}

-- The styles, in the order the palette lists them. The widget (colors.luau) keeps its own copy;
-- tests/message.test.luau checks they match.
options.STYLES = { "glass", "solid" }

-- The pieces setup{ positions = … } can move. The widget (placement.luau) keeps its own copy;
-- tests/placement.test.luau checks they match.
options.PIECES = { "notice", "hud", "columnMap" }

-- Spot names for positions, to OmniShell aligns. Plain names first; OmniShell's own work too.
options.SPOTS = {
    top = "top", bottom = "bottom", center = "center", middle = "center",
    left = "leading", right = "trailing",
    topLeft = "topLeading", topRight = "topTrailing", bottomLeft = "bottomLeading", bottomRight = "bottomTrailing",
    leading = "leading", trailing = "trailing",
    topLeading = "topLeading", topTrailing = "topTrailing", bottomLeading = "bottomLeading", bottomTrailing = "bottomTrailing",
}
local SPOT_LIST = "top, bottom, center, left, right, topLeft, topRight, bottomLeft or bottomRight"

export type Position = { at: string, x: number, y: number }
export type Keys = { windowState: string?, cheatSheet: string?, bring: string? }
export type Options = {
    notices: boolean,
    cheatSheet: boolean,
    noticeOwnToggles: boolean,
    noticeOpenedElsewhere: boolean,
    sheetFollowsLayout: boolean,
    sheetFollowsMode: boolean,
    sheetRunsActions: boolean,
    columnMap: boolean,
    followAppearance: boolean,
    tint: number?,
    style: string?,
    noticePosition: string,
    positions: { [string]: Position }?,
    bringHere: boolean,
    hyper: string?,
    settings: any?,
    keys: Keys?,
    hide: { string }?,
    labels: { [string]: string }?,
    showWorkspaces: boolean?,
    showFloating: boolean?,
    updateCheck: boolean,
    componentsOnHover: boolean,
}

local KNOWN = {
    notices = "boolean|table", cheatSheet = "boolean|table", columnMap = "boolean", followAppearance = "boolean", bringHere = "boolean", updateCheck = "boolean", componentsOnHover = "boolean",
    tint = "number", style = "string", positions = "table", hyper = "string", settings = "table", keys = "table", hide = "table", labels = "table",
}
local KEY_NAMES = { windowState = true, cheatSheet = true, bring = true }
-- notices = { … } and cheatSheet = { … }: their switches, each to its field in Options, in the
-- order a problem lists them.
local SWITCHES: { [string]: { { string } } } = {
    notices = { { "ownToggles", "noticeOwnToggles" }, { "openedElsewhere", "noticeOpenedElsewhere" } },
    cheatSheet = { { "runsActions", "sheetRunsActions" }, { "followsMode", "sheetFollowsMode" },
        { "followsLayout", "sheetFollowsLayout" }, { "workspaces", "showWorkspaces" }, { "floating", "showFloating" } },
}
-- Options earlier versions had in their place, removed in 0.4.0: unknown now, but the log names
-- the new spelling.
local REMOVED = {
    noticeOwnToggles = "notices = { ownToggles = … }",
    noticeOpenedElsewhere = "notices = { openedElsewhere = … }",
    noticePosition = "positions = { window = … }",
    sheetRunsActions = "cheatSheet = { runsActions = … }",
    sheetFollowsMode = "cheatSheet = { followsMode = … }",
    sheetFollowsLayout = "cheatSheet = { followsLayout = … }",
    showWorkspaces = "cheatSheet = { workspaces = … }",
    showFloating = "cheatSheet = { floating = … }",
}

-- One key for keys = { … }: a single character other than "+" or a space, or a key name
-- (letters and digits, starting with a letter: "F5", "Space", "Slash"). Not a chord: Signpost
-- adds Hyper itself, so "Shift+G" would bind nothing.
function options.isKey(v: string): boolean
    if utf8.len(v) == 1 then return not string.find(v, "^[+ \t\r\n]$") end
    return string.match(v, "^[A-Za-z][A-Za-z0-9]*$") ~= nil
end

-- A real number: not NaN and not math.huge either way.
local function finite(v: any): boolean
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end
options.finite = finite

function options.normalize(raw: any): (Options, { string })
    local problems: { string } = {}
    local out: Options = { notices = true, cheatSheet = true, noticeOwnToggles = true, sheetFollowsMode = true,
        noticeOpenedElsewhere = true, sheetFollowsLayout = true, sheetRunsActions = true,
        columnMap = true, followAppearance = true, bringHere = true, updateCheck = true,
        componentsOnHover = false, noticePosition = "bottom" }
    if raw == nil then return out, problems end
    if type(raw) ~= "table" then
        table.insert(problems, "options must be a table, got " .. type(raw))
        return out, problems
    end

    -- A type in KNOWN, or one of several ("boolean|table").
    local function fits(want: string, value: any): boolean
        for t in string.gmatch(want, "[^|]+") do
            if type(value) == t then return true end
        end
        return false
    end
    for name, value in raw do
        local want = KNOWN[name]
        if not want then
            local now = (REMOVED :: any)[name]
            table.insert(problems, "unknown option " .. tostring(name) .. if now then " (now " .. now .. ")" else "")
        elseif not fits(want, value) then
            table.insert(problems, string.format("%s must be a %s, got %s", tostring(name),
                (string.gsub(want, "|", " or a ")), type(value)))
        end
    end
    local function ok(name: string): boolean
        return raw[name] ~= nil and fits(KNOWN[name], raw[name])
    end

    -- true or false, or a table that turns the feature on with its switches.
    for name, switches in SWITCHES do
        if not ok(name) then continue end
        local value = raw[name]
        if type(value) == "boolean" then
            (out :: any)[name] = value
            continue
        end
        (out :: any)[name] = true
        for k, v in value do
            local field: string? = nil
            for _, pair in switches do
                if pair[1] == k then field = pair[2] end
            end
            if not field then
                local names = {}
                for _, pair in switches do table.insert(names, pair[1]) end
                table.insert(problems, "unknown " .. name .. "." .. tostring(k) .. " (" .. table.concat(names, ", ") .. ")")
            elseif type(v) ~= "boolean" then
                table.insert(problems, name .. "." .. tostring(k) .. " must be a boolean, got " .. type(v))
            else
                (out :: any)[field] = v
            end
        end
    end
    if ok("columnMap") then out.columnMap = raw.columnMap end
    if ok("followAppearance") then out.followAppearance = raw.followAppearance end
    if ok("bringHere") then out.bringHere = raw.bringHere end
    if ok("updateCheck") then out.updateCheck = raw.updateCheck end
    if ok("componentsOnHover") then out.componentsOnHover = raw.componentsOnHover end
    if ok("tint") then
        if finite(raw.tint) and raw.tint >= 0 and raw.tint <= 1 then
            out.tint = raw.tint
        else
            table.insert(problems, "tint must be from 0 to 1, got " .. tostring(raw.tint))
        end
    end
    if ok("style") then
        if table.find(options.STYLES, raw.style) then
            out.style = raw.style
        else
            table.insert(problems, "style must be \"" .. table.concat(options.STYLES, "\" or \"") .. "\", got " .. raw.style)
        end
    end
    if ok("positions") then
        local positions: { [string]: Position } = {}
        for piece, v in raw.positions do
            -- A notice about a window sits on that window: its top or bottom.
            if piece == "window" then
                if v == "top" or v == "bottom" then
                    out.noticePosition = v
                else
                    table.insert(problems, "positions.window must be \"top\" or \"bottom\", got " .. tostring(v))
                end
                continue
            end
            if type(piece) ~= "string" or not table.find(options.PIECES, piece) then
                table.insert(problems, "unknown position " .. tostring(piece) .. " (window, "
                    .. table.concat(options.PIECES, ", ") .. ")")
                continue
            end
            -- A spot name, or { at = spot name, x = points right, y = points down }.
            local at, x, y = v, 0, 0
            if type(v) == "table" then
                at, x, y = v.at or "", v.x or 0, v.y or 0
            end
            local align = if type(at) == "string" then options.SPOTS[at] else nil
            if not align then
                table.insert(problems, "positions." .. piece .. " must be " .. SPOT_LIST .. ", got " .. tostring(at))
            elseif not finite(x) or not finite(y) then
                table.insert(problems, "positions." .. piece .. ": x and y must be numbers (points)")
            else
                positions[piece] = { at = align, x = x, y = y }
            end
        end
        out.positions = positions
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
            if not KEY_NAMES[k] then
                table.insert(problems, "unknown key " .. tostring(k) .. " (windowState, cheatSheet, bring)")
            elseif type(v) ~= "string" or not options.isKey(v) then
                table.insert(problems, "keys." .. tostring(k) .. " must be one key, such as \"I\", \"/\" or \"F5\""
                    .. " (Signpost adds Hyper itself)")
            else
                (keys :: any)[k] = v
            end
        end
        out.keys = keys
    end
    return out, problems
end

return options
