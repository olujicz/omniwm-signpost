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
    { widget = "signpost-pomodoro", views = { "compact", "expanded", "overlay" } },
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
eq("widget", list[1].widget, "world-clock")
eq("dark panel: pomodoro", components.isDarkPanel("signpost-pomodoro"), true)
eq("dark panel: other", components.isDarkPanel("world-clock"), false)
eq("wantsOverlay: true", components.wantsOverlay({ views = { "overlay" } }), true)
eq("wantsOverlay: false", components.wantsOverlay({ priority = 60 }), false)
local withOv = components.mounts({ { id = "pomodoro", widget = "signpost-pomodoro", enabled = true } }, catalog)
eq("overlay view picked up", withOv[1].overlay, "overlay")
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


-- Hide until hover.
eq("onHover: var", components.onHover({ ["signpost.components"] = "hover" }), true)
eq("onHover: other value", components.onHover({ ["signpost.components"] = "always" }), false)
eq("onHover: no vars", components.onHover(nil), false)
local z = components.zone(1512, 37, { x = 662, w = 188, h = 37 })
eq("zone: notch x", z.x, 662)
eq("zone: notch w", z.w, 188)
z = components.zone(1920, 24, nil)
eq("zone: middle x", z.x, 860)
eq("zone: middle w", z.w, 200)
eq("zone: narrow display", components.zone(150, 24, nil).w, 150)
local st: any = {}
eq("track: in", components.track(st, "zone", true), true)
eq("track: second part", components.track(st, "panel", true), true)
eq("track: one left", components.track(st, "zone", false), true)
eq("track: all left", components.track(st, "panel", false), false)
eq("track: leaving twice", components.track(st, "panel", false), false)

if failures > 0 then
    error(failures .. " failure(s) in components")
end
print("ok: components")
