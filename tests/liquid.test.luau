-- Run: tests/run.sh (or: luau tests/liquid.test.luau)
-- liquid builds a native glass piece: solidify layer, glass body with room around it, content.
local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local liquid = require("../shell/widgets/signpost/liquid")
local function kind(name: string)
    return function(p) p.kind = name; return p end
end
local k = { box = kind("box"), stack = kind("stack"), glass = kind("glass"), shape = kind("shape") }

local out = liquid({ key = "pill", dy = -20, decorative = true }, 80, 24, 12,
    { fill = "surface/0.3", shadow = "shadow/0.2", blur = 14 }, kind("row"), { gap = 7, "child" }, k)
check("outer stack is the piece's size", out.kind == "stack" and out.w == 80 and out.h == 24 and out.dy == -20)
check("outer keeps placing props", out.key == "pill" and out.decorative == true)
local solidify, glass, content = out[1], out[2], out[3]
check("solidify: invisible material for Reduce Transparency", solidify.kind == "box" and solidify.material == "regular"
    and solidify.blurRadius == 0 and solidify.saturation == 1 and solidify.decorative == true and solidify.radius == 12)
check("glass body has room around the shape", glass.kind == "glass" and glass.w == 128 and glass.h == 72
    and glass.dx == -24 and glass.dy == -24)
check("glass takes the look", glass.fill == "surface/0.3" and glass.shadow == "shadow/0.2" and glass.blurRadius == 14)
local shape = glass[1]
check("shape is the surface, without input", shape.kind == "shape" and shape.w == 80 and shape.h == 24
    and shape.radius == 12 and shape.dx == 24 and shape.dy == 24 and shape.hit == false)
check("content fills the piece", content.kind == "row" and content.w == 80 and content.h == 24 and content[1] == "child"
    and content.key == "content")

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: liquid")
