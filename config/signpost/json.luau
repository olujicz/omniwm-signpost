--!strict
-- JSON encoder for init.luau (it has no json global). Tested by tests/json.test.luau.

local json = {}

local ESCAPES: { [string]: string } = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
-- Deeper than this is a mistake (Signpost's own payloads nest a few levels).
local MAX_DEPTH = 32

local function quote(s: string): string
    -- Explicit byte range, not %c: in OmniWM's locale %c also matches UTF-8 continuation
    -- bytes 0x80-0x9f, which broke emoji and "·" ("Command words must be valid UTF-8").
    return '"' .. string.gsub(s, '[%z\1-\31"\\]', function(c: string): string
        return ESCAPES[c] or string.format("\\u%04x", string.byte(c))
    end) .. '"'
end

-- json.object(t) marks `t` as an object, so it encodes as {} even while empty (a map such as
-- prefs.labels). Returns `t`.
local objects: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any
function json.object<T>(t: T): T
    objects[t] = true
    return t
end

local function isArray(t: { [any]: any }): boolean
    if objects[t] then return false end
    local n = 0
    for _ in t do
        n += 1
    end
    return n == #t
end

local function number(v: number): string
    -- JSON has no inf or nan.
    if v ~= v or v == math.huge or v == -math.huge then return "null" end
    return if v == math.floor(v) and math.abs(v) < 2 ^ 53 then string.format("%d", v) else tostring(v)
end

local function encode(v: any, open: { [any]: boolean }, depth: number): string
    local kind = type(v)
    if kind == "string" then
        return quote(v)
    elseif kind == "number" then
        return number(v)
    elseif kind == "boolean" then
        return tostring(v)
    elseif kind == "table" then
        if open[v] then error("json.encode: a table contains itself", 0) end
        if depth > MAX_DEPTH then error("json.encode: nested deeper than " .. MAX_DEPTH, 0) end
        open[v] = true
        local parts: { string } = {}
        if isArray(v) then
            for _, item in v do
                table.insert(parts, encode(item, open, depth + 1))
            end
            open[v] = nil
            return "[" .. table.concat(parts, ",") .. "]"
        end
        -- Object keys: strings, and numbers spelled out. One spelling twice (1 and "1") is an error,
        -- not a duplicate key.
        local keys: { string } = {}
        local values: { [string]: any } = {}
        for k, item in v do
            local name: string
            if type(k) == "string" then
                name = k
            elseif type(k) == "number" then
                name = number(k)
            else
                error("json.encode: can't use a " .. type(k) .. " as an object key", 0)
            end
            if values[name] ~= nil then error("json.encode: key " .. name .. " appears twice", 0) end
            values[name] = item
            table.insert(keys, name)
        end
        table.sort(keys)
        for _, k in keys do
            table.insert(parts, quote(k) .. ":" .. encode(values[k], open, depth + 1))
        end
        open[v] = nil
        return "{" .. table.concat(parts, ",") .. "}"
    end
    return "null"
end

-- Tables with keys 1..n (and the empty table) become arrays, unless marked with json.object;
-- others objects with sorted keys. Errors on a table that contains itself, on nesting deeper
-- than MAX_DEPTH, and on keys that aren't strings or numbers or that clash once spelled out.
function json.encode(v: any): string
    return encode(v, {}, 0)
end

return json
