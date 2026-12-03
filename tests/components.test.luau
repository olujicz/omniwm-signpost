-- Run: tests/run.sh (or: luau tests/components.test.luau)
local components = require("../shell/widgets/signpost/components")

local failures = 0
local function eq(name: string, got: any, want: any)
    if got ~= want then
        failures += 1
        print("FAIL " .. name .. ": got " .. tostring(got) .. ", want " .. tostring(want))
    end
end

local catalog = {
    { widget = "world-clock", views = { "compact", "expanded" } },
    { widget = "media", views = { "peek", "bar", "expanded" } },
    { widget = "note", views = { "expanded" } },
    { widget = "broken", views = { "compact" }, error = "syntax error" },
    { widget = "empty", views = {} },
}
local infos = {
    { id = "tokyo", widget = "world-clock", title = "Tokyo", enabled = true },
    { id = "music", widget = "media", title = "", enabled = true },
    { id = "off", widget = "world-clock", enabled = false },
    { id = "note", widget = "note", enabled = true },
    { id = "bad", widget = "broken", enabled = true },
    { id = "failed", widget = "world-clock", enabled = true, error = "init failed" },
    { id = "missing", widget = "not-installed", enabled = true },
    { id = "none", widget = "empty", enabled = true },
}

local list = components.mounts(infos, catalog)
eq("count", #list, 3)
eq("order", list[1].id, "tokyo")
eq("compact view", list[1].compact, "compact")
eq("expanded view", list[1].expanded, "expanded")
eq("title", list[1].title, "Tokyo")
eq("bar before peek", list[2].compact, "bar")
eq("empty title falls back to widget", list[2].title, "media")
eq("only view", list[3].compact, "expanded")
eq("no second expanded", list[3].expanded, nil)
eq("nothing configured", #components.mounts(nil, nil), 0)
eq("no catalog", #components.mounts(infos, {}), 0)

local left, right = components.split(list, true)
eq("left", #left, 2)
eq("right", #right, 1)
eq("right item", right[1].id, "note")
left, right = components.split(list, false)
eq("no notch left", #left, 3)
eq("no notch right", #right, 0)
left, right = components.split({ list[1] }, true)
eq("one item left", #left, 1)

if failures > 0 then
    error(failures .. " failure(s) in components")
end
print("ok: components")
