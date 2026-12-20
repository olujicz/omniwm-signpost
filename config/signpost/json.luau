--!strict
-- JSON encoder for init.luau (it has no json global). Tested by tests/json.test.luau.

local json = {}

local ESCAPES: { [string]: string } = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }

local function quote(s: string): string
    -- Explicit byte range, not %c: in OmniWM's locale %c also matches UTF-8 continuation
    -- bytes 0x80-0x9f, which broke emoji and "·" ("Command words must be valid UTF-8").
    return '"' .. string.gsub(s, '[%z\1-\31"\\]', function(c: string): string
        return ESCAPES[c] or string.format("\\u%04x", string.byte(c))
    end) .. '"'
end

local function isArray(t: { [any]: any }): boolean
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

local function encode(v: any): string
    local kind = type(v)
    if kind == "string" then
        return quote(v)
    elseif kind == "number" then
        return number(v)
    elseif kind == "boolean" then
        return tostring(v)
    elseif kind == "table" then
        local parts: { string } = {}
        if isArray(v) then
            for _, item in v do
                table.insert(parts, encode(item))
            end
            return "[" .. table.concat(parts, ",") .. "]"
        end
        -- Object keys: strings, and numbers spelled out.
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
            values[name] = item
            table.insert(keys, name)
        end
        table.sort(keys)
        for _, k in keys do
            table.insert(parts, quote(k) .. ":" .. encode(values[k]))
        end
        return "{" .. table.concat(parts, ",") .. "}"
    end
    return "null"
end

-- Tables with keys 1..n (and the empty table) become arrays, others objects with sorted keys.
-- Errors on keys that aren't strings or numbers.
json.encode = encode

return json
