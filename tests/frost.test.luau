-- Run: tests/run.sh (or: luau tests/frost.test.luau)
-- frost splits a material surface: material outside without a fill, tint and content inside.
local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local frost = require("../shell/widgets/signpost/frost")
local function row(p) p.kind = "row"; return p end
local function stack(p) p.kind = "stack"; return p end

local out = frost(row, { key = "chip", material = "glass", fill = "surface/0.3", radius = 13, pad = 10, dy = 6,
    appear = { opacity = 0 }, decorative = true, blurRadius = 30, onClick = "x", "child" }, stack)
check("outer is a stack", out.kind == "stack")
check("outer keeps material, shape, motion, place", out.key == "chip" and out.material == "glass" and out.radius == 13
    and out.dy == 6 and out.appear ~= nil and out.decorative == true)
check("outer has no fill", out.fill == nil)
check("outer takes the blur", out.blurRadius == 30 and out[1].blurRadius == nil)
local inner = out[1]
check("inner keeps tint, padding, input, children", inner.kind == "row" and inner.fill == "surface/0.3"
    and inner.pad == 10 and inner.onClick == "x" and inner[1] == "child" and inner.radius == 13)
check("inner has no material or motion", inner.material == nil and inner.appear == nil and inner.dy == nil)

local plain = frost(row, { key = "plain", fill = "#000000" }, stack)
check("no material: built as is", plain.kind == "row" and plain.key == "plain")

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: frost")
