-- Run: tests/run.sh (or: luau tests/alert.test.luau)
local fake = require("./fakeshell")
local alert = require("../shell/widgets/signpost/alert")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local function parse(raw: string) return alert.parse(raw, fake.json.decode) end

local a, err = parse('{"title":"Standup"}')
check("minimal: parses", a ~= nil, err)
if a then
    check("minimal: default symbol", a.symbol == "bell.fill")
    check("minimal: default button", a.button == "Open")
    check("minimal: every display", a.display == nil)
    check("minimal: lead is the text", alert.lead(a, 100) == "")
    check("minimal: never expires", not alert.expired(a, 1e12))
end

check("no title", parse('{"text":"x"}') == nil)
check("not an object", parse('[1]') == nil)
check("bad JSON", parse('{') == nil)
check("http url refused", parse('{"title":"x","url":"http://example.com"}') == nil)
check("unknown accent", parse('{"title":"x","accent":"pink"}') == nil)
check("bad start", parse('{"title":"x","start":"soon"}') == nil)
check("too large", parse('{"title":"' .. string.rep("x", 5000) .. '"}') == nil)

local m = parse('{"title":"All-Hands","url":"https://meet.google.com/abc-defg-hij","button":"Join",'
    .. '"symbol":"video.fill","accent":"red","start":1000,"until":4000}')
check("meeting: parses", m ~= nil)
if m then
    check("meeting: url", m.url == "https://meet.google.com/abc-defg-hij")
    check("meeting: accent", m.accentName == "red")
    check("meeting: in 3 min", alert.lead(m, 820) == "Starts in 3 min", alert.lead(m, 820))
    check("meeting: now", alert.lead(m, 990) == "Starting now", alert.lead(m, 990))
    check("meeting: started", alert.lead(m, 1130) == "Started 2 min ago", alert.lead(m, 1130))
    check("meeting: not expired before until", not alert.expired(m, 3999))
    check("meeting: expired at until", alert.expired(m, 4000))
end

if failures > 0 then
    error(failures .. " alert test(s) failed")
end
print("ok: alert")
