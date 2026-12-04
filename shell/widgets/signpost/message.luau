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
    -- The window to sit at, in the display's top-left points (from init.luau); nil = top of the screen.
    window: { x: number, y: number, w: number, h: number }?,
}

local MAX_BYTES = 4096
local DEFAULT_SECONDS = 1.8
local MIN_SECONDS, MAX_SECONDS = 0.5, 10

local ACCENTS: { [string]: string } = {
    blue = "#0a84ff",
    amber = "#ffb340",
    green = "#30d158",
    red = "#ff453a",
    purple = "#bf5af2",
    gray = "#8e8e93",
}

local LOOKS = { pill = true, glass = true, banner = true, chip = true, hud = true }

local message = {}
message.looks = { "pill", "glass", "banner", "chip", "hud" }

function message.isLook(name: string): boolean
    return LOOKS[name] == true
end

local function optionalString(t: any, key: string): (string?, string?)
    local v = t[key]
    if v == nil or v == "" then return nil, nil end
    if type(v) ~= "string" then return nil, key .. " must be a string" end
    return v, nil
end

function message.parse(raw: string, decode: (string) -> (any, string?)): (Notice?, string?)
    if #raw > MAX_BYTES then return nil, "notice too large" end
    local t, decodeErr = decode(raw)
    if type(t) ~= "table" or t[1] ~= nil then
        return nil, decodeErr or "notice must be a JSON object"
    end

    local title = t.title
    if type(title) ~= "string" or title == "" then return nil, "title is required" end

    local fields: { [string]: string? } = {}
    for _, key in { "text", "detail", "bundle", "symbol", "display" } do
        local v, err = optionalString(t, key)
        if err then return nil, err end
        fields[key] = v
    end

    local accent, accentName = ACCENTS.blue, "blue"
    if t.accent ~= nil then
        local a = tostring(t.accent)
        accentName = nil
        if ACCENTS[a] then
            accent, accentName = ACCENTS[a], a
        elseif string.match(a, "^#%x%x%x%x%x%x$") then
            accent = a
        else
            return nil, "unknown accent: " .. a
        end
    end

    local look: string? = nil
    if t.look ~= nil then
        local l = tostring(t.look)
        if not LOOKS[l] then return nil, "unknown look: " .. l end
        look = l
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
    }, nil
end

-- Whether the island instance on `display` shows `notice`: the named display, else the
-- display whose active workspace is the focused one (island.focused is keyboard focus, not this).
-- `notice.display` may be a display id (bar.monitorId, e.g. "display:2"; unique) or a name (can repeat).
-- Which island instance shows a notice: the named display (id or name), else the one whose bar
-- holds the focused workspace. `focusedWorkspace` is that workspace's id (its raw name, from
-- ctx.data.workspaces); display names can repeat, ids can't.
function message.isTarget(notice: Notice, display: string, workspaces: { any }?, focusedWorkspace: string?,
    monitorId: string?): boolean
    if notice.display then return notice.display == monitorId or notice.display == display end
    if not focusedWorkspace then return false end
    for _, w in workspaces or {} do
        if w.id == focusedWorkspace then return true end
    end
    return false
end

-- `sheet` trigger values: "<toggle|open|close>" or "<action> <display id>" (init.luau sends the
-- focused display, which works on displays without a workspace bar).
function message.sheetCommand(value: string?): (string, string?)
    local action, display = string.match(value or "", "^([a-z]+)[ ]+([^ ]+)$")
    if action then return action, display end
    local only = string.match(value or "", "^([a-z]+)$")
    return only or "toggle", nil
end

-- Where a window notice goes: the part of the window on this display (local top-left points).
-- Nil when a `cardH`-tall card, `inset` above the bottom edge, wouldn't fit between `top` (the
-- menu bar) and that edge; the caller then shows it at the top of the display.
function message.windowPlacement(win: { x: number, y: number, w: number, h: number }, width: number,
    height: number, top: number, cardH: number, inset: number): { x: number, y: number, w: number, h: number }?
    local x = math.max(win.x, 0)
    local y = math.max(win.y, top)
    local right = math.min(win.x + win.w, width)
    local bottom = math.min(win.y + win.h, height)
    if right - x < 1 or bottom - y < cardH + inset then return nil end
    return { x = x, y = math.max(win.y, 0), w = right - x, h = bottom - math.max(win.y, 0) }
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
