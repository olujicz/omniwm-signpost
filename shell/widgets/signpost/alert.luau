--!strict
-- Parses and checks an alert: a large card in the middle of every display that stays until it
-- is answered (its button, Dismiss or Escape) or its `until` time passes. For what must not be
-- missed, such as a meeting about to start. The layer that draws it is alertlayer.luau.
-- Pure: no ui/omniwm globals, so tests run outside OmniShell. The caller passes a JSON decoder.
--   omniwmctl shell trigger signpost alert '<json>'   fields: title (required), text, detail,
--       symbol, accent, url, button, start, until, display
--   omniwmctl shell trigger signpost alert off

local message = require("./message")

export type Alert = {
    title: string,
    text: string,
    detail: string,
    symbol: string,
    accent: string,
    accentName: string?,
    url: string?, -- https only; the button opens it
    button: string, -- the button's label
    start: number?, -- Unix seconds: a countdown to it takes the place of `text`
    stop: number?, -- Unix seconds (`until` in the JSON): the alert goes by itself then
    display: string?, -- nil: every display
}

local MAX_BYTES = 4096
local DEFAULT_SYMBOL = "bell.fill"
local DEFAULT_BUTTON = "Open"

local alert = {}

local function optionalString(t: any, key: string): (string?, string?)
    local v = t[key]
    if v == nil or v == "" then return nil, nil end
    if type(v) ~= "string" then return nil, key .. " must be a string" end
    return v, nil
end

local function optionalTime(t: any, key: string): (number?, string?)
    local v = t[key]
    if v == nil then return nil, nil end
    local n = tonumber(v)
    if n == nil or n ~= n then return nil, key .. " must be a number (Unix seconds)" end
    return n, nil
end

function alert.parse(raw: string, decode: (string) -> (any, string?)): (Alert?, string?)
    if #raw > MAX_BYTES then return nil, "alert too large" end
    local ok, t, decodeErr = pcall(decode, raw)
    if not ok then return nil, tostring(t) end
    if type(t) ~= "table" or t[1] ~= nil then
        return nil, decodeErr or "alert must be a JSON object"
    end
    return alert.check(t)
end

function alert.check(t: any): (Alert?, string?)
    local title = t.title
    if type(title) ~= "string" or title == "" then return nil, "title is required" end

    local fields: { [string]: string? } = {}
    for _, key in { "text", "detail", "symbol", "url", "button", "display" } do
        local v, err = optionalString(t, key)
        if err then return nil, err end
        fields[key] = v
    end
    local url = fields.url
    if url and string.sub(url, 1, 8) ~= "https://" then return nil, "url must start with https://" end

    local accent, accentName = message.ACCENTS.blue.hex, "blue"
    if t.accent ~= nil then
        local a = tostring(t.accent)
        local named = message.ACCENTS[a]
        if not named then return nil, "unknown accent: " .. a end
        accent, accentName = named.hex, a
    end

    local start, startErr = optionalTime(t, "start")
    if startErr then return nil, startErr end
    local stop, stopErr = optionalTime(t, "until")
    if stopErr then return nil, stopErr end

    return {
        title = title,
        text = fields.text or "",
        detail = fields.detail or "",
        symbol = fields.symbol or DEFAULT_SYMBOL,
        accent = accent,
        accentName = accentName,
        url = url,
        button = fields.button or DEFAULT_BUTTON,
        start = start,
        stop = stop,
        display = fields.display,
    }, nil
end

-- The line under the title at `now`: a countdown to `start` when there is one, else `text`.
function alert.lead(a: Alert, now: number?): string
    if a.start == nil or now == nil then return a.text end
    local minutes = math.floor(((a.start :: number) - now) / 60 + 0.5)
    if minutes >= 1 then return string.format("Starts in %d min", minutes) end
    if minutes <= -1 then return string.format("Started %d min ago", -minutes) end
    return "Starting now"
end

-- Whether the alert's time is up at `now`.
function alert.expired(a: Alert, now: number?): boolean
    return a.stop ~= nil and now ~= nil and now >= (a.stop :: number)
end

return alert
