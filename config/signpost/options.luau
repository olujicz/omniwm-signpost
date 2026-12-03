--!strict
-- Checks setup() options. A wrong type is dropped (the default applies) and described in
-- `problems`, which setup logs: a typo in init.luau must not stop the rest of it.
-- Tested by tests/options.test.luau.

local options = {}

export type Keys = { windowState: string?, cheatSheet: string? }
export type Options = {
    notices: boolean,
    cheatSheet: boolean,
    noticeOwnToggles: boolean,
    noticeOpenedElsewhere: boolean,
    sheetFollowsLayout: boolean,
    sheetFollowsMode: boolean,
    sheetRunsActions: boolean,
    hyper: string?,
    settings: any?,
    keys: Keys?,
    hide: { string }?,
    labels: { [string]: string }?,
    showWorkspaces: boolean?,
    showFloating: boolean?,
}

local KNOWN = {
    notices = "boolean", cheatSheet = "boolean", noticeOwnToggles = "boolean", noticeOpenedElsewhere = "boolean", sheetFollowsLayout = "boolean", sheetFollowsMode = "boolean", sheetRunsActions = "boolean", showWorkspaces = "boolean", showFloating = "boolean",
    hyper = "string", settings = "table", keys = "table", hide = "table", labels = "table",
}
local KEY_NAMES = { windowState = true, cheatSheet = true }

function options.normalize(raw: any): (Options, { string })
    local problems: { string } = {}
    local out: Options = { notices = true, cheatSheet = true, noticeOwnToggles = true, sheetFollowsMode = true,
        noticeOpenedElsewhere = true, sheetFollowsLayout = true, sheetRunsActions = true }
    if raw == nil then return out, problems end
    if type(raw) ~= "table" then
        table.insert(problems, "options must be a table, got " .. type(raw))
        return out, problems
    end

    for name, value in raw do
        local want = KNOWN[name]
        if not want then
            table.insert(problems, "unknown option " .. tostring(name))
        elseif type(value) ~= want then
            table.insert(problems, string.format("%s must be a %s, got %s", tostring(name), want, type(value)))
        end
    end
    local function ok(name: string): boolean
        return raw[name] ~= nil and type(raw[name]) == KNOWN[name]
    end

    if ok("notices") then out.notices = raw.notices end
    if ok("cheatSheet") then out.cheatSheet = raw.cheatSheet end
    if ok("noticeOwnToggles") then out.noticeOwnToggles = raw.noticeOwnToggles end
    if ok("noticeOpenedElsewhere") then out.noticeOpenedElsewhere = raw.noticeOpenedElsewhere end
    if ok("sheetFollowsLayout") then out.sheetFollowsLayout = raw.sheetFollowsLayout end
    if ok("sheetFollowsMode") then out.sheetFollowsMode = raw.sheetFollowsMode end
    if ok("sheetRunsActions") then out.sheetRunsActions = raw.sheetRunsActions end
    if ok("showWorkspaces") then out.showWorkspaces = raw.showWorkspaces end
    if ok("showFloating") then out.showFloating = raw.showFloating end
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
                table.insert(problems, "unknown key " .. tostring(k) .. " (windowState, cheatSheet)")
            elseif type(v) ~= "string" or v == "" then
                table.insert(problems, "keys." .. tostring(k) .. " must be a key name such as \"I\" or \"/\"")
            else
                (keys :: any)[k] = v
            end
        end
        out.keys = keys
    end
    return out, problems
end

return options
