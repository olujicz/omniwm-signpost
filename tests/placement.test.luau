-- Run: tests/run.sh (or: luau tests/placement.test.luau)
-- Where the display's pieces sit (placement.luau), and the two halves agreeing on the pieces.
local placement = require("../shell/widgets/signpost/placement")
local options = require("../config/signpost/options")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local same = #placement.PIECES == #options.PIECES
for i, v in placement.PIECES do
    same = same and options.PIECES[i] == v
end
check("pieces: same in the config half", same)
local aligns = { top = true, bottom = true, center = true, leading = true, trailing = true,
    topLeading = true, topTrailing = true, bottomLeading = true, bottomTrailing = true }
for name, align in options.SPOTS do
    check("spot " .. name .. " is an align the widget reads", aligns[align] == true
        and placement.read({ ["signpost.position.notice"] = align .. " 0 0" }, "notice", "top").align == align)
end

-- read: the var, else the default; a bad var is the default.
local p = placement.read(nil, "notice", "top")
check("read: default", p.align == "top" and p.x == 0 and p.y == 0)
p = placement.read({ ["signpost.position.columnMap"] = "bottomTrailing -4 12.5" }, "columnMap", "bottom")
check("read: var", p.align == "bottomTrailing" and p.x == -4 and p.y == 12.5)
check("read: unknown align", placement.read({ ["signpost.position.notice"] = "upperLeft 0 0" }, "notice", "top").align == "top")
check("read: bad nudge", placement.read({ ["signpost.position.notice"] = "top x 0" }, "notice", "top").align == "top")

-- offset: gaps from the edges and the sides, then the nudge.
local dx, dy = placement.offset({ align = "top", x = 0, y = 0 }, 32, 20)
check("offset: top", dx == 0 and dy == 32)
dx, dy = placement.offset({ align = "bottomLeading", x = 5, y = -3 }, 32, 20)
check("offset: bottom left, nudged", dx == placement.SIDE + 5 and dy == -23, dx .. "," .. dy)
dx, dy = placement.offset({ align = "topTrailing", x = 0, y = 0 }, 32, 20)
check("offset: top right", dx == -placement.SIDE and dy == 32)
dx, dy = placement.offset({ align = "center", x = 0, y = 0 }, 32, 20)
check("offset: center", dx == 0 and dy == 0)
dx, dy = placement.offset({ align = "trailing", x = 0, y = 0 }, 32, 20)
check("offset: right middle", dx == -placement.SIDE and dy == 0)

-- flips: motion made for one edge is mirrored on the other; the middle keeps it.
check("flips: top piece at the bottom", placement.flips({ align = "bottomLeading", x = 0, y = 0 }, "top"))
check("flips: bottom piece at the top", placement.flips({ align = "topTrailing", x = 0, y = 0 }, "bottom"))
check("flips: not on its own edge", not placement.flips({ align = "topLeading", x = 0, y = 0 }, "top"))
check("flips: not in the middle", not placement.flips({ align = "center", x = 0, y = 0 }, "top"))

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: placement")
