--!strict
-- Parses and checks a Signpost notice.
-- Pure: no ui/omniwm globals, so tests run outside OmniShell. The caller
-- passes a JSON decoder (json.decode in the shell).

export type Notice = {
    title: string,
    text: string,
    detail: string,
    bundle: string?,
    symbol: string?,
    accent: string,
    accentName: string?, -- the named accent, if one (blue when none was given)
    look: string?,
    seconds: number,
    display: string?,
    -- A command from init.luau exported with fromWidgets (omniwm.command(name, fn, { fromWidgets =
    -- true })): clicking the notice runs it.
    command: string?,
    -- The window to sit at, in the display's top-left points (from init.luau); nil = top of the screen.
    window: { x: number, y: number, w: number, h: number }?,
}

local MAX_BYTES = 4096
local DEFAULT_SECONDS = 1.8
local MIN_SECONDS, MAX_SECONDS = 0.5, 30

local message = {}

-- The named notice accents: the dark-mode hex value, and the system color colors.luau uses so
-- the accent adapts to light mode. bin/signpost-notice keeps its own copy of the names;
-- tests/notice-cli.test.sh checks it against this one.
local ACCENTS: { [string]: { hex: string, role: string } } = {
    blue = { hex = "#0a84ff", role = "blue" },
    amber = { hex = "#ffb340", role = "orange" },
    green = { hex = "#30d158", role = "green" },
    red = { hex = "#ff453a", role = "red" },
    purple = { hex = "#bf5af2", role = "purple" },
    gray = { hex = "#8e8e93", role = "gray" },
}
message.ACCENTS = ACCENTS

-- The notice looks. The config half (core.luau) and bin/signpost-notice keep their own copies;
-- tests/message.test.luau and tests/notice-cli.test.sh check them against this one.
message.LOOKS = { "glass", "banner", "hud" }

-- Looks that were removed: a notice or `look` trigger naming one gets the default look.
message.RETIRED = { chip = true, pill = true }

function message.isLook(name: string): boolean
    return table.find(message.LOOKS, name) ~= nil
end

-- A string field, or nil when it is missing or empty; the error when it isn't a string.
-- alert.luau uses it too.
function message.optionalString(t: any, key: string): (string?, string?)
    local v = t[key]
    if v == nil or v == "" then return nil, nil end
    if type(v) ~= "string" then return nil, key .. " must be a string" end
    return v, nil
end

-- Decodes `raw` (a `what`: notice or alert) and checks that it is a JSON object of at most
-- MAX_BYTES. alert.luau uses it too.
function message.decodeObject(raw: string, decode: (string) -> (any, string?), what: string): (any, string?)
    if #raw > MAX_BYTES then return nil, what .. " too large" end
    -- json.decode returns nil and the reason for bad JSON; pcall covers a decoder that throws.
    local ok, t, decodeErr = pcall(decode, raw)
    if not ok then return nil, tostring(t) end
    if type(t) ~= "table" or t[1] ~= nil then
        return nil, decodeErr or what .. " must be a JSON object"
    end
    return t, nil
end

function message.parse(raw: string, decode: (string) -> (any, string?)): (Notice?, string?)
    local t, err = message.decodeObject(raw, decode, "notice")
    if not t then return nil, err end
    return message.check(t)
end

-- Checks a notice given as a table with the JSON's fields (the widget's own notices use it).
function message.check(t: any): (Notice?, string?)
    local title = t.title
    if type(title) ~= "string" or title == "" then return nil, "title is required" end

    local fields: { [string]: string? } = {}
    for _, key in { "text", "detail", "bundle", "symbol", "display", "command" } do
        local v, err = message.optionalString(t, key)
        if err then return nil, err end
        fields[key] = v
    end

    local accent, accentName = ACCENTS.blue.hex, "blue"
    if t.accent ~= nil then
        local a = tostring(t.accent)
        accentName = nil
        if ACCENTS[a] then
            accent, accentName = ACCENTS[a].hex, a
        elseif string.match(a, "^#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]$") then
            accent = a
        else
            return nil, "unknown accent: " .. a
        end
    end

    local look: string? = nil
    if t.look ~= nil then
        local l = tostring(t.look)
        if message.RETIRED[l] then
            look = nil
        elseif not message.isLook(l) then
            return nil, "unknown look: " .. l
        else
            look = l
        end
    end

    local seconds = DEFAULT_SECONDS
    if t.seconds ~= nil then
        local s = tonumber(t.seconds)
        if s == nil or s ~= s then return nil, "seconds must be a number" end
        seconds = math.clamp(s, MIN_SECONDS, MAX_SECONDS)
    end

    local window: { x: number, y: number, w: number, h: number }? = nil
    local wx, wy, ww, wh = tonumber(t.windowX), tonumber(t.windowY), tonumber(t.windowW), tonumber(t.windowH)
    if wx and wy and ww and wh and ww > 0 and wh > 0 then
        window = { x = wx, y = wy, w = ww, h = wh }
    end

    return {
        window = window,
        title = title,
        text = fields.text or "",
        detail = fields.detail or "",
        bundle = fields.bundle,
        symbol = fields.symbol,
        accent = accent,
        accentName = accentName,
        look = look,
        seconds = seconds,
        display = fields.display,
        command = fields.command,
    }, nil
end

-- Whether the island instance on `display` shows `notice`: the named display (id or name),
-- else the display whose active workspace is the focused one (island.focused is keyboard focus,
-- not this). `notice.display` may be a display id (bar.monitorId, e.g. "display:2"; unique) or a
-- name (can repeat). `focusedWorkspace` is the focused workspace's id (its raw name, from
-- ctx.data.workspaces). The display's workspaces come from its bar; `navWorkspace` (the
-- island's navigation.workspace, the display's active workspace) covers a display with no bar.
function message.isTarget(notice: Notice, display: string, workspaces: { any }?, focusedWorkspace: string?,
    monitorId: string?, navWorkspace: string?): boolean
    if notice.display then return notice.display == monitorId or notice.display == display end
    if not focusedWorkspace then return false end
    if navWorkspace ~= nil and navWorkspace == focusedWorkspace then return true end
    for _, w in workspaces or {} do
        if w.id == focusedWorkspace then return true end
    end
    return false
end

-- Whether this display shows the focused workspace, from its navigation snapshot: true when
-- either is unknown, so the caller shows rather than stays quiet for good.
function message.showsFocused(navWorkspace: string?, focusedWorkspace: string?): boolean
    return navWorkspace == nil or focusedWorkspace == nil or navWorkspace == focusedWorkspace
end

-- `sheet` trigger values: "<toggle|open|close>" or "<action> <display id>" (init.luau sends the
-- focused display, which works on displays without a workspace bar).
function message.sheetCommand(value: string?): (string, string?)
    local action, display = string.match(value or "", "^([a-z]+)[ ]+([^ ]+)$")
    if action then return action, display end
    local only = string.match(value or "", "^([a-z]+)$")
    return only or "toggle", nil
end

-- Where a window notice goes: the part of the window on this display (local top-left points),
-- between `top` (below the menu bar) and `bottom` (above the Dock), so a card at the rect's top
-- or bottom edge clears both. Nil when a `cardH`-tall card plus `inset` wouldn't fit, or the
-- slice is less than half as wide as the card (`cardW`, looks.width); the caller then shows it at the
-- top of the display. A slice narrower than the card widens around its centre, kept on the
-- display, so the card is never cut off at the display's edge.
function message.windowPlacement(win: { x: number, y: number, w: number, h: number }, width: number,
    bottom: number, top: number, cardH: number, inset: number, cardW: number?): { x: number, y: number, w: number, h: number }?
    local x = math.max(win.x, 0)
    local y = math.max(win.y, top)
    local right = math.min(win.x + win.w, width)
    local low = math.min(win.y + win.h, bottom)
    local w = right - x
    if w < 1 or low - y < cardH + inset then return nil end
    if cardW and w < cardW then
        if w < cardW / 2 then return nil end
        local centre = x + w / 2
        w = math.min(cardW, width)
        x = math.clamp(centre - w / 2, 0, width - w)
    end
    return { x = x, y = y, w = w, h = low - y }
end

-- The bottom of the area windows use (above the Dock), display-local: from the island's
-- usableRect when it looks right, else the display's height.
function message.usableBottom(r: { y: number, h: number }?, height: number): number
    if r and r.y + r.h <= height and r.y + r.h > height / 2 then return r.y + r.h end
    return height
end

-- Where a notice (or the column map) at the top of the display goes: under the menu bar.
function message.noticeTop(menuBar: number?): number
    return (menuBar or 0) + 8
end

-- A notice's appear and exit motion mirrored top to bottom, for a card at the bottom of a
-- window: the looks slide in from above. Changes `props` in place.
function message.mirrorMotion(props: { [string]: any })
    for _, name in { "appear", "exit" } do
        local m = props[name]
        if type(m) == "table" and type(m.dy) == "number" then
            local copy = table.clone(m)
            copy.dy = -m.dy
            props[name] = copy
        end
    end
end

-- A rough width for `text` in the system font when the shell can't measure it: an average
-- character is a little over half the size wide, a bit more when bold. Errs wide, so text
-- isn't cut short.
function message.estimateWidth(text: string, size: number, weight: string?): number
    local n = utf8.len(text) or #text
    local per = if weight == "semibold" or weight == "bold" then 0.62 else 0.58
    return math.ceil(n * size * per)
end

return message
