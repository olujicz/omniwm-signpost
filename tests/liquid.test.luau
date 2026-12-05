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

local veiled = liquid({ key = "v" }, 100, 50, 20, { fill = "#00000000", cover = "surface/0.7", veil = "#ffffff0f",
    blur = 14 }, kind("row"), {}, k)
local veil = veiled[4]
check("veil: over the content, whole piece, decorative", veil ~= nil and veil.key == "veil" and veil.w == 100
    and veil.h == 50 and veil.radius == 20 and veil.fill == "#ffffff0f" and veil.decorative == true)
local clear = liquid({ key = "n" }, 100, 50, 20, { fill = "#00000000", veil = "#00000000" }, kind("row"), {}, k)
check("no veil when clear", clear[4] == nil)

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: liquid")
