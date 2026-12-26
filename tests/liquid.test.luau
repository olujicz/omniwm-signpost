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
check("glass takes the look", glass.fill == "surface/0.3" and glass.shadow == "shadow/0.2" and glass.blurRadius == 14
    and glass.shadowRadius == 16 and glass.rim == nil)
local shape = glass[1]
check("shape is the surface, without input", shape.kind == "shape" and shape.w == 80 and shape.h == 24
    and shape.radius == 12 and shape.dx == 24 and shape.dy == 24 and shape.hit == false)
check("content fills the piece", content.kind == "row" and content.w == 80 and content.h == 24 and content[1] == "child"
    and content.key == "content")

local lit = liquid({ key = "sheet" }, 100, 50, 20, { fill = "f", shadow = "s", blur = 30, saturation = 1.8, rim = 0.35,
    light = { x = 0, y = -1 }, shadowRadius = 20, shadowOffset = { x = 0, y = 8 } }, kind("column"), {}, k)
local g = lit[2]
check("glass takes optics and shadow overrides", g.saturation == 1.8 and g.rim == 0.35 and g.light.y == -1
    and g.shadowRadius == 20 and g.shadowOffset.y == 8)

local covered = liquid({ key = "c" }, 100, 50, 20, { fill = "#00000000", cover = "surface/0.7", edge = "e", sheen = "s",
    blur = 14 }, kind("row"), {}, k)
local body, sheen = covered[3], covered[4]
check("cover tints the content and draws the hairline", body.fill == "surface/0.7" and body.radius == 20
    and body.border == "e" and body.borderWidth == 0.5)
check("sheen: a hairline all round, inside the edge", sheen.key == "sheen" and sheen.w == 99 and sheen.h == 49
    and sheen.dx == 0.5 and sheen.border == "s" and sheen.borderWidth == 0.5)
check("no sheen without one", out[4] == nil)
local inner = covered[2][1]
check("covered: the glass shape sits a hairline in, concentric, so its circular corners stay under the cover",
    inner.w == 99 and inner.h == 49 and inner.dx == 24.5 and inner.dy == 24.5 and inner.radius == 19.5, inner.w)

-- One pixel on a display that isn't Retina: every edge a whole point.
local plain = liquid({ key = "p" }, 100, 50, 20, { fill = "f", cover = "c", edge = "e", sheen = "s", hairline = 1 },
    kind("row"), {}, k)
check("hairline from the look", plain[3].borderWidth == 1 and plain[4].borderWidth == 1 and plain[4].dx == 1
    and plain[4].w == 98 and plain[2][1].w == 98 and plain[2][1].radius == 19, plain[3].borderWidth)

local roomy = liquid({ key = "r" }, 100, 50, 20, { fill = "f", margin = 36 }, kind("row"), {}, k)
check("margin: more room for a big shadow", roomy[2].w == 172 and roomy[2].dx == -36 and roomy[2][1].dx == 36,
    roomy[2].w)

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: liquid")
