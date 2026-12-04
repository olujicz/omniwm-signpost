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

-- Tables with keys 1..n (and the empty table) become arrays; others objects with sorted keys.
function json.encode(v: any): string
    local kind = type(v)
    if kind == "string" then
        return quote(v)
    elseif kind == "number" then
        -- JSON has no inf or nan.
        if v ~= v or v == math.huge or v == -math.huge then return "null" end
        return if v == math.floor(v) and math.abs(v) < 2 ^ 53 then string.format("%d", v) else tostring(v)
    elseif kind == "boolean" then
        return tostring(v)
    elseif kind == "table" then
        local parts: { string } = {}
        if isArray(v) then
            for _, item in v do
                table.insert(parts, json.encode(item))
            end
            return "[" .. table.concat(parts, ",") .. "]"
        end
        local keys: { string } = {}
        for k in v do
            table.insert(keys, tostring(k))
        end
        table.sort(keys)
        for _, k in keys do
            local item = v[k]
            if item == nil then item = v[tonumber(k)] end
            table.insert(parts, quote(k) .. ":" .. json.encode(item))
        end
        return "{" .. table.concat(parts, ",") .. "}"
    end
    return "null"
end

return json
