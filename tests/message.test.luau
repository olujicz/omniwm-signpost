-- Run: tests/run.sh (or: luau tests/message.test.luau)
local message = require("../shell/widgets/signpost/message")

local failures = 0
local function check(name: string, cond: boolean)
    if not cond then
        failures += 1
        print("FAIL " .. name)
    end
end

-- The shell injects json.decode; here raw strings map to fixed tables.
local FIXTURES: { [string]: any } = {}
local count = 0
local function fixture(t: any): string
    count += 1
    local key = "fixture" .. count
    FIXTURES[key] = t
    return key
end
local function decode(raw: string): (any, string?)
    local t = FIXTURES[raw]
    if t == nil then return nil, "invalid JSON" end
    return t, nil
end

local function parse(t: any)
    return message.parse(fixture(t), decode)
end

local n, err = parse({ title = "Built" })
check("defaults: ok", n ~= nil and err == nil)
check("defaults: seconds", n and n.seconds == 1.8)
check("defaults: accent", n and n.accent == "#0a84ff" and n.accentName == "blue")
check("defaults: text", n and n.text == "" and n.detail == "")
check("defaults: look", n and n.look == nil)

n = parse({ title = "a", accent = "amber" })
check("accent amber", n and n.accent == "#ffb340" and n.accentName == "amber")
n = parse({ title = "a", accent = "#12ab34" })
check("accent hex", n and n.accent == "#12ab34" and n.accentName == nil)
n, err = parse({ title = "a", accent = "pink" })
check("accent unknown", n == nil and err == "unknown accent: pink")

n = parse({ title = "a", seconds = 0.1 })
check("seconds low clamp", n and n.seconds == 0.5)
n = parse({ title = "a", seconds = 99 })
check("seconds high clamp", n and n.seconds == 30)
n, err = parse({ title = "a", seconds = "abc" })
check("seconds not a number", n == nil and err ~= nil)

n = parse({ title = "a", look = "hud" })
check("look hud", n and n.look == "hud")
n, err = parse({ title = "a", look = "neon" })
check("look unknown", n == nil and err == "unknown look: neon")
n = parse({ title = "a", look = "chip" })
check("look removed: default", n and n.look == nil)

n, err = parse({})
check("title missing", n == nil and err == "title is required")
n, err = parse({ title = "" })
check("title empty", n == nil and err == "title is required")

n, err = message.parse(string.rep("x", 4097), decode)
check("too large", n == nil and err == "notice too large")
n, err = message.parse("{not json", decode)
check("bad json", n == nil and err ~= nil)
n, err = message.parse("[1]", function() return { 1 }, nil end)
check("not an object", n == nil and err ~= nil)

n = parse({ title = "a", foo = "bar", bundle = "com.apple.Safari", symbol = "star", display = "DELL" })
check("unknown field ignored", n ~= nil)
check("optional fields kept", n and n.bundle == "com.apple.Safari" and n.symbol == "star" and n.display == "DELL")

n = parse({ title = "a", bundle = "", display = "" })
check("empty optionals become nil", n and n.bundle == nil and n.display == nil)

-- Window anchor: all four numbers give notice.window; anything less is ignored.
n = parse({ title = "a", windowX = 10, windowY = 33, windowW = 800, windowH = 600 })
check("window anchor", n and n.window and n.window.x == 10 and n.window.y == 33 and n.window.w == 800 and n.window.h == 600)
n = parse({ title = "a", windowX = 10, windowY = 33 })
check("partial window anchor ignored", n and n.window == nil)
n = parse({ title = "a" })
check("no window anchor", n and n.window == nil)

-- Which island instance shows a notice: the named display (id or name), else the one whose bar
-- holds the focused workspace, matched by id (the raw name; display names can repeat).
local phl = { display = "PHL", workspaces = { { id = "2", name = "🌐", focused = false }, { id = "3", name = "🤖", focused = true } } }
local dell = { display = "DELL", workspaces = { { id = "1", name = "🤖", focused = true } } }
local focused = "3"
check("target: named display", message.isTarget({ display = "DELL" } :: any, dell.display, dell.workspaces, focused))
check("target: named other display", not message.isTarget({ display = "DELL" } :: any, phl.display, phl.workspaces, focused))
check("target: focused display", message.isTarget({} :: any, phl.display, phl.workspaces, focused))
check("target: same display name on the other bar", not message.isTarget({} :: any, dell.display, dell.workspaces, focused))
check("target: by id", message.isTarget({ display = "display:2" } :: any, "LG", nil, focused, "display:2"))
check("target: same name, other id", not message.isTarget({ display = "display:2" } :: any, "LG", nil, focused, "display:3"))
check("target: by id without a workspace bar", message.isTarget({ display = "display:3" } :: any, "PHL", {}, focused, "display:3"))
check("target: no bar data", not message.isTarget({} :: any, "PHL", nil, focused))

-- `sheet` trigger values: "<action>" or "<action> <display id>".
local action, display = message.sheetCommand("toggle display:3")
check("sheet command with display", action == "toggle" and display == "display:3")
action, display = message.sheetCommand("close")
check("sheet command alone", action == "close" and display == nil)
action = message.sheetCommand("")
check("sheet command default", action == "toggle")

-- A window notice sits inside the visible part of the window, `inset` from its bottom (or top) edge;
-- nil (show it at the top instead) when the card wouldn't fit there.
local place = message.windowPlacement({ x = 100, y = 50, w = 800, h = 600 }, 1920, 1080, 33, 44, 28)
check("window placement", place and place.x == 100 and place.y == 50 and place.w == 800 and place.h == 600)
check("window mostly above the display", message.windowPlacement({ x = 0, y = -500, w = 800, h = 550 }, 1920, 1080, 33, 150, 28) == nil)
check("window off the display", message.windowPlacement({ x = 2000, y = 0, w = 800, h = 600 }, 1920, 1080, 33, 44, 28) == nil)
place = message.windowPlacement({ x = -100, y = 600, w = 800, h = 900 }, 1920, 1080, 33, 44, 28)
check("window clipped to the display", place and place.x == 0 and place.y == 600 and place.w == 700 and place.h == 480)
place = message.windowPlacement({ x = 0, y = 0, w = 800, h = 600 }, 1920, 1080, 33, 44, 28)
check("window under the menu bar starts below it", place and place.y == 33 and place.h == 567)

-- Width estimate when the shell can't measure: grows with the text, wider when bold, counts characters.
local plain, bold = message.estimateWidth("Floating", 13), message.estimateWidth("Floating", 13, "semibold")
check("estimate: about half the size per character", plain >= 50 and plain <= 70, plain)
check("estimate: bold is wider", bold > plain)
check("estimate: characters, not bytes", message.estimateWidth("✦ G", 12) == message.estimateWidth("x G", 12))
check("estimate: empty is zero", message.estimateWidth("", 13) == 0)


-- Review fixes: targeting without a bar, placement width and Dock, the chip, mirrored motion.
check("target: no bar, navigation shows the focused workspace", message.isTarget({} :: any, "PHL", {}, "3", nil, "3"))
check("target: no bar, another workspace", not message.isTarget({} :: any, "PHL", {}, "3", nil, "4"))
check("showsFocused", message.showsFocused("2", "2") and not message.showsFocused("2", "3")
    and message.showsFocused(nil, "3") and message.showsFocused("2", nil))
local narrow = message.windowPlacement({ x = 1800, y = 100, w = 120, h = 600 }, 1920, 1080, 33, 44, 28, 200)
check("narrow window at the edge: widened, kept on the display", narrow ~= nil and narrow.w == 200 and narrow.x == 1720)
check("far too narrow: top of the display", message.windowPlacement({ x = 100, y = 100, w = 60, h = 600 }, 1920, 1080, 33, 44, 28, 200) == nil)
check("wide enough: as it is", (message.windowPlacement({ x = 100, y = 50, w = 800, h = 600 }, 1920, 1080, 33, 44, 28, 200) :: any).w == 800)
local docked = message.windowPlacement({ x = 0, y = 40, w = 800, h = 1040 }, 1920, 1000, 33, 44, 28, 200)
check("bottom stops at the Dock", docked ~= nil and docked.y + docked.h == 1000)
check("usableBottom: from usableRect", message.usableBottom({ y = 33, h = 967 }, 1080) == 1000)
check("usableBottom: odd rect ignored", message.usableBottom({ y = 0, h = 2000 }, 1080) == 1080 and message.usableBottom(nil, 1080) == 1080)
check("noticeTop: under the menu bar", message.noticeTop(24, nil) == 32)
check("noticeTop: under the meeting chip", message.noticeTop(24, 26) == 64)
local motion = { appear = { opacity = 0, dy = -8 }, exit = { opacity = 0 } }
local appear = motion.appear
message.mirrorMotion(motion)
check("mirrorMotion: rises from below", motion.appear.dy == 8 and appear.dy == -8 and motion.exit.dy == nil)

-- Lists the two halves can't share (the config half can't require widget files): they must stay the same.
local function sameList(a: { string }, b: { string }): boolean
    if #a ~= #b then return false end
    for i, v in a do
        if b[i] ~= v then return false end
    end
    return true
end
local core = require("../config/signpost/core")
local options = require("../config/signpost/options")
local colors = require("../shell/widgets/signpost/colors")
local looks = require("../shell/widgets/signpost/looks")
check("looks: same in the config half", sameList(core.LOOKS, message.LOOKS))
local configStyles = table.clone(options.STYLES)
table.sort(configStyles)
check("styles: same in the config half", sameList(configStyles, colors.STYLE_NAMES))
local sized = 0
for _, look in message.LOOKS do
    check("looks: " .. look .. " has a size", looks.MAX_WIDTH[look] ~= nil and looks.HEIGHT[look] ~= nil)
end
for _ in looks.MAX_WIDTH do
    sized += 1
end
check("looks: no size for an unknown look", sized == #message.LOOKS)

-- A window notice is measured at the width its look really draws, so it is never cut off.
local long = { title = "A rather long title for a notice", text = string.rep("words ", 20), detail = "and a detail",
    symbol = "bell.fill", accent = "#0a84ff" }
local function builtWidth(look: string, C): number
    local fakeUI = setmetatable({}, { __index = function(_, kind)
        return function(props) props.kind = kind; return props end
    end })
    local build, props = looks.build(look, long, { ui = fakeUI, raw = fakeUI, C = C })
    return build(props).w
end
for _, look in { "pill", "glass", "banner" } do
    local w = looks.width(look, colors.themed, long)
    check("width: " .. look .. " as built", w == builtWidth(look, colors.themed), w)
    check("width: " .. look .. " at most its widest", w <= looks.MAX_WIDTH[look], w)
end
check("width: a long pill is past 400", looks.width("pill", colors.themed, long) > 400)
local solid = colors.make(nil, nil, "solid")
for _, look in { "glass", "pill" } do
    check("width: solid draws " .. look .. " as its banner", looks.width(look, solid, long) == looks.width("banner", solid, long))
end
check("width: solid banner is wide for long text", looks.width("banner", solid, long) > 300, looks.width("banner", solid, long))
local edge = message.windowPlacement({ x = 1620, y = 100, w = 300, h = 600 }, 1920, 1080, 33, 44, 28,
    looks.width("pill", colors.themed, long))
check("width: wide card at the display's edge stays on it", edge ~= nil and edge.x + edge.w <= 1920
    and edge.w >= looks.width("pill", colors.themed, long), edge and edge.x)

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: message")
