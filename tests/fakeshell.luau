-- Fakes of OmniShell's globals for the widget (root.luau takes them as `deps`): `ui` builds plain
-- tables ({ kind = "row", ... }), `omniwm` records timers, logs, commands and the store, and
-- `json` decodes the JSON the tests send. Not a test itself (tests/run.sh runs *.test.luau).

local fake = {}

-- ui.<kind>{ ... } -> the props table, with `kind` set.
fake.ui = setmetatable({}, { __index = function(_, kind)
    return function(props)
        props = props or {}
        props.kind = kind
        return props
    end
end })

-- A minimal JSON decoder: objects, arrays, strings (with \" \\ \n \t \uXXXX for ASCII), numbers,
-- true, false, null.
local function decode(text: string): any
    local i = 1
    local function ws()
        while true do
            local c = string.sub(text, i, i)
            if c == " " or c == "\n" or c == "\t" or c == "\r" then i += 1 else return end
        end
    end
    local value
    local function str(): string
        i += 1 -- opening quote
        local out = {}
        while true do
            local c = string.sub(text, i, i)
            if c == "" then error("unterminated string") end
            if c == '"' then
                i += 1
                return table.concat(out)
            end
            if c == "\\" then
                local e = string.sub(text, i + 1, i + 1)
                if e == "u" then
                    table.insert(out, utf8.char(tonumber(string.sub(text, i + 2, i + 5), 16) :: number))
                    i += 6
                else
                    table.insert(out, ({ n = "\n", t = "\t", r = "\r" } :: any)[e] or e)
                    i += 2
                end
            else
                table.insert(out, c)
                i += 1
            end
        end
    end
    function value(): any
        ws()
        local c = string.sub(text, i, i)
        if c == "{" then
            i += 1
            local t = {}
            ws()
            if string.sub(text, i, i) == "}" then
                i += 1
                return t
            end
            while true do
                ws()
                local k = str()
                ws()
                assert(string.sub(text, i, i) == ":", "expected :")
                i += 1
                t[k] = value()
                ws()
                local d = string.sub(text, i, i)
                i += 1
                if d == "}" then return t end
                assert(d == ",", "expected ,")
            end
        elseif c == "[" then
            i += 1
            local t = {}
            ws()
            if string.sub(text, i, i) == "]" then
                i += 1
                return t
            end
            while true do
                table.insert(t, value())
                ws()
                local d = string.sub(text, i, i)
                i += 1
                if d == "]" then return t end
                assert(d == ",", "expected ,")
            end
        elseif c == '"' then
            return str()
        elseif string.sub(text, i, i + 3) == "true" then
            i += 4
            return true
        elseif string.sub(text, i, i + 4) == "false" then
            i += 5
            return false
        elseif string.sub(text, i, i + 3) == "null" then
            i += 4
            return nil
        end
        local num = string.match(text, "^-?[0-9.eE+-]+", i)
        if not num then error("bad JSON at " .. i) end
        i += #num
        return tonumber(num)
    end
    local v = value()
    return v
end
fake.json = { decode = decode }

-- A fresh omniwm: `timers` waiting (fire them with fire()), `logs`, `ran` commands, the store,
-- and HTTP `requests`.
-- `refuseTimers = true` makes omniwm.after refuse, as OmniShell does past 32 pending timers.
function fake.omniwm()
    local o = { timers = {}, logs = {}, ran = {}, stored = {}, refuseTimers = false }
    function o.after(_seconds: number, fn)
        if o.refuseTimers then return nil, "too many timers" end
        local timer = { fn = fn, cancelled = false }
        function timer.cancel(self) self.cancelled = true end
        table.insert(o.timers, timer)
        return timer
    end
    function o.fire()
        local waiting = o.timers
        o.timers = {}
        for _, t in waiting do
            if not t.cancelled then t.fn() end
        end
    end
    -- omniwm.http: recorded in `requests` ({ request, callback, cancelled }); answer one with
    -- req.callback(result). `refuseHttp = "reason"` makes it refuse.
    o.requests = {}
    function o.http(request, callback)
        if o.refuseHttp then return nil, o.refuseHttp end
        local handle = { request = request, callback = callback, cancelled = false }
        function handle.cancel(self) self.cancelled = true end
        table.insert(o.requests, handle)
        return handle
    end
    function o.log(text: string) table.insert(o.logs, text) end
    function o.run(command: string) table.insert(o.ran, command) end
    o.invoked = {} -- omniwm.invokeFlexCommand names
    function o.invokeFlexCommand(name: string) table.insert(o.invoked, name) end
    o.store = {
        get = function(k: string) return o.stored[k] end,
        set = function(k: string, v: any) o.stored[k] = v end,
    }
    return o
end

-- Every node of `tree` (depth first), with the path of kinds to it.
function fake.walk(tree: any, visit: (node: any) -> ())
    if type(tree) ~= "table" then return end
    visit(tree)
    for _, child in ipairs(tree) do
        fake.walk(child, visit)
    end
end

-- The first node that `match` accepts, else nil.
function fake.find(tree: any, match: (node: any) -> boolean): any
    local found = nil
    fake.walk(tree, function(n)
        if found == nil and match(n) then found = n end
    end)
    return found
end

return fake
