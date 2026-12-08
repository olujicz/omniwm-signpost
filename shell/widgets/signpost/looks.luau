--!nonstrict
-- The notice looks (pill, glass, banner, hud). Each builds from `t`, the tree being built:
--   t = { ui = the constructors to build with: plain `ui`, or looks.decorative(ui) for a notice
--         on a window, so it never takes the clicks meant for the window under it;
--         raw = plain `ui` (native glass bodies are never decorative); C = the colors (colors.luau) }
-- looks.build returns the constructor and its props; noticelayer.luau places the result.
-- No ui/omniwm globals: tests pass their own constructors (tests/looks.test.luau).

local message = require("./message")
local colors = require("./colors")
local liquid = require("./liquid")

local looks = {}

local SOFT = { response = 0.42, bounce = 0.08 }

-- Constructors from `ui` that mark every node decorative.
function looks.decorative(ui)
    return setmetatable({}, { __index = function(_, name)
        local make = ui[name]
        return function(props)
            props.decorative = true
            return make(props)
        end
    end })
end

-- The app's icon. OmniShell can't say whether an app is installed; it draws `placeholder` when
-- it finds no icon. That is the notice's own symbol in its accent, not a dashed square.
local function icon(t, m, size: number)
    local U = t.ui
    if not m.bundle then return nil end
    return U.icon{ key = "icon", app = m.bundle, w = size, h = size, placeholder = m.symbol }
end

local function muted(t, text: string, size: number, maxWidth: number)
    local U, C = t.ui, t.C
    if text == "" then return nil end
    return U.text{ key = "detail", text = text, size = size, color = C.muted, lines = 1, maxWidth = maxWidth }
end

local function body(t, text: string, size: number, weight: string, maxWidth: number, lines: number?)
    local U, C = t.ui, t.C
    if text == "" then return nil end
    return U.text{ key = "text", text = text, size = size, weight = weight, color = C.text, lines = lines or 1,
        maxWidth = maxWidth }
end

-- Append the non-nil items of `items` to `t` (nil holes would end the child list).
local function push(t, ...)
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if v ~= nil then t[#t + 1] = v end
    end
    return t
end

-- The glass for liquid.luau: the style's tint, shadow, blur and optics.
local function liquidLook(t)
    local C = t.C
    return colors.liquidLook(C, C.glass, C.style.liquidBlur)
end

-- Props that place a piece (they go on liquid.luau's outer stack, not on its content).
local PLACING = { "key", "align", "dx", "dy", "appear", "exit", "onClick", "cursor", "decorative" }

-- A notice look on native Liquid Glass (liquid.luau): `build` and `props` make the content of a
-- w × h piece; noticeLayer adds the placing props, which go on the outer stack.
local function onLiquid(t, build, props, w: number, h: number, radius: number, align: string?, look: any?)
    local U = t.ui
    -- Taken now: U is the decorative set only while the look is built.
    local k = { box = U.box, stack = U.stack, glass = t.raw.glass, shape = t.raw.shape }
    return function(p)
        local outer = {}
        for _, name in PLACING do
            outer[name] = p[name]
            p[name] = nil
        end
        p.align = align
        return liquid(outer, w, h, radius, look or liquidLook(t), build, p, k)
    end, props
end

-- The width of the widest of `texts` ({ text, size, weight? }), at most `max`: measured with
-- ctx.format.measure (m.measure) when there is one, else estimated (message.estimateWidth). Parentheses keep the width only
-- (measure also returns the height).
local function textWidth(m, texts, max: number): number
    local w = 0
    for _, t in texts do
        if t[1] ~= "" then
            w = math.max(w, if m.measure then (m.measure(t[1], { size = t[2], weight = t[3] }))
                else message.estimateWidth(t[1], t[2], t[3]))
        end
    end
    return math.min(max, math.ceil(w) + 2)
end

-- The sum of `widths` (nil skipped) plus `gap` between them and `pad` on both sides.
local function rowWidth(pad: number, gap: number, widths: { number? }): number
    local w, n = 2 * pad, 0
    for _, x in widths do
        if x then
            w += x
            n += 1
        end
    end
    return w + math.max(0, n - 1) * gap
end

-- Each look returns a constructor and its props; render places it under the menu bar.
local LOOKS = {}

-- A one-line Liquid Glass capsule, the glass notice's small sibling: the symbol in the accent (or the app's icon),
-- the title, then text and detail in the muted color, as macOS's own small status capsules are.
local PILL_H, PILL_PAD, PILL_GAP = 36, 14, 8

-- The pill's parts: (width, title width, rest width or nil, mark width, rest).
local function pillSize(m): (number, number, number?, number, string)
    local rest = if m.text ~= "" and m.detail ~= "" then m.text .. " · " .. m.detail
        else if m.text ~= "" then m.text else m.detail
    local titleW = textWidth(m, { { m.title, 13, "semibold" } }, 200)
    local restW = if rest ~= "" then textWidth(m, { { rest, 13 } }, 260) else nil
    -- An app's icon stands in for the symbol; there is no room for both on one line.
    local markW = if m.bundle then 20 else 18
    return rowWidth(PILL_PAD, PILL_GAP, { markW, titleW, restW }), titleW, restW, markW, rest
end

function LOOKS.pill(t, m)
    local U, C, MOTION = t.ui, t.C, t.C.style.motion
    local w, titleW, restW, markW, rest = pillSize(m)
    local props = push({
        key = "pill", gap = PILL_GAP,
        appear = { opacity = 0, dy = -10, scale = 0.94, animate = MOTION },
        exit = { opacity = 0, dy = -6, animate = 0.16 },
        -- With the gap, PILL_PAD points from each edge (a row's `pad` would also squeeze the text).
        U.box{ key = "start", w = PILL_PAD - PILL_GAP, h = 1 },
    }, icon(t, m, markW) or U.symbol{ key = "symbol", name = m.symbol, size = 14, weight = "semibold", color = m.accent, w = markW },
        U.text{ key = "label", text = m.title, size = 13, weight = "semibold", color = C.text, lines = 1, maxWidth = titleW },
        if rest ~= "" then U.text{ key = "text", text = rest, size = 13, color = C.muted, lines = 1, maxWidth = restW }
        else nil,
        U.box{ key = "end", w = PILL_PAD - PILL_GAP, h = 1 })
    return onLiquid(t, U.row, props, w, PILL_H, PILL_H / 2)
end

-- The glass notice hugs its text on native glass (a glass body needs its size up front, so the
-- text is measured with ctx.format.measure when there is one, else estimated):
-- title on the first line, text and detail on the second, cut short with "…" past NOTICE_MAX.
-- When text and detail together don't fit there, the detail gets a third line of its own (and
-- the notice grows to NOTICE_TALL_H), so a long text can't push it out of sight.
local NOTICE_MIN, NOTICE_MAX = 160, 400
local NOTICE_H, NOTICE_TALL_H = 48, 64
local NOTICE_PAD = 16
local NOTICE_MARK_W = 30
local NOTICE_TEXT_MAX = NOTICE_MAX - (2 * NOTICE_PAD + NOTICE_MARK_W + 12)

-- The glass notice's second and third lines: (second, third), third "" when it all fits on two.
local function glassLines(m): (string, string)
    if m.text == "" or m.detail == "" then
        return (if m.text ~= "" then m.text else m.detail), ""
    end
    local joined = m.text .. " · " .. m.detail
    if textWidth(m, { { joined, 12 } }, NOTICE_TEXT_MAX + 1) <= NOTICE_TEXT_MAX then return joined, "" end
    return m.text, m.detail
end

-- Liquid Glass capsule, like macOS's own heads-up notices: plain text, accent only on the symbol.
-- With an app, the symbol sits as a badge on its icon, as on the HUD.
-- The glass notice's parts: (width, text width, chrome, second line, third line).
local function glassSize(m): (number, number, number, string, string)
    local chrome = 2 * NOTICE_PAD + NOTICE_MARK_W + 12
    local second, third = glassLines(m)
    local textW = textWidth(m, { { m.title, 13, "semibold" }, { second, 12 }, { third, 11 } }, NOTICE_TEXT_MAX)
    return math.clamp(chrome + textW, NOTICE_MIN, NOTICE_MAX), textW, chrome, second, third
end

function LOOKS.glass(t, m)
    local U, C, MOTION = t.ui, t.C, t.C.style.motion
    local markW = NOTICE_MARK_W
    local w, textW, chrome, second, third = glassSize(m)
    local h = if third ~= "" then NOTICE_TALL_H else NOTICE_H
    -- A short notice held at NOTICE_MIN: the room left over goes half to each side, so the
    -- symbol and text sit in the middle instead of leaving a gap on the right.
    local side = math.max(0, w - chrome - textW) / 2
    local lines = push({ key = "lines", gap = 1, align = "leading", center = false, w = w - chrome - 2 * side,
        U.text{ key = "label", text = m.title, size = 13, weight = "semibold", color = C.text, lines = 1, maxWidth = textW },
    }, if second ~= "" then U.text{ key = "second", text = second, size = 12, color = C.text, lines = 1, maxWidth = textW }
        else nil,
        if third ~= "" then U.text{ key = "detail", text = third, size = 11, color = C.text, lines = 1, maxWidth = textW }
        else nil)
    local mark = if m.bundle
        then U.stack{ key = "mark", w = markW, h = markW,
            icon(t, m, 28),
            U.stack{ key = "badge", w = 16, h = 16, radius = 8, fill = m.accent, align = "bottomTrailing", dx = 3, dy = 3,
                U.symbol{ name = m.symbol, size = 8, weight = "bold", color = m.onAccent or C.onAccent } } }
        else U.symbol{ key = "mark", name = m.symbol, size = 18, weight = "semibold", color = m.accent, w = markW }
    local props = { key = "glass", gap = 12,
        appear = { opacity = 0, scale = 0.9, dy = -8, animate = MOTION },
        exit = { opacity = 0, scale = 0.96, dy = -4, animate = 0.18 },
        -- With the gap, NOTICE_PAD points from each edge (a row's `pad` would also squeeze the lines).
        U.box{ key = "start", w = NOTICE_PAD - 12 + side, h = 1 },
        mark,
        U.column(lines),
        U.box{ key = "end", w = NOTICE_PAD - 12 + side, h = 1 },
    }
    return onLiquid(t, U.row, props, w, h, NOTICE_H / 2)
end

-- The glass style's banner, like a macOS notification on native glass (macOS 27 UI Kit,
-- Notifications: radius 20, a 32 pt app icon 14 pt in, text from 58 pt, title SF Pro Bold 13
-- and the text Regular 13, both in the label color): the app's icon (or the symbol), the
-- title and the text below it; accent only on the symbol, which sits as a badge on the icon.
local BANNER_H, BANNER_MAX, BANNER_RADIUS = 64, 420, 20
local BANNER_ICON, BANNER_MARK_W, BANNER_PAD, BANNER_GAP = 32, 34, 14, 10
local BANNER_CHROME = 2 * BANNER_PAD + BANNER_MARK_W + BANNER_GAP

-- The banner's second line: text and detail.
local function subtitleOf(m): string
    return if m.text ~= "" and m.detail ~= "" then m.text .. " · " .. m.detail
        else if m.text ~= "" then m.text else m.detail
end

-- The glass banner's parts: (width, text width).
local function glassBannerSize(m): (number, number)
    local textW = textWidth(m, { { m.title, 13, "bold" }, { subtitleOf(m), 13 } }, BANNER_MAX - BANNER_CHROME)
    return math.max(240, BANNER_CHROME + textW), textW
end

local function glassBanner(t, m, subtitle: string)
    local U, C, MOTION = t.ui, t.C, t.C.style.motion
    local markW = BANNER_MARK_W
    local chrome = BANNER_CHROME
    local w, textW = glassBannerSize(m)
    local lines = push({ key = "lines", gap = 2, align = "leading", center = false, w = w - chrome,
        U.text{ key = "title", text = m.title, size = 13, weight = "bold", color = C.text, lines = 1,
            maxWidth = textW },
    }, if subtitle ~= "" then U.text{ key = "subtitle", text = subtitle, size = 13, color = C.text, lines = 1,
        maxWidth = textW } else nil)
    local mark = if m.bundle
        then U.stack{ key = "mark", w = markW, h = markW,
            icon(t, m, BANNER_ICON),
            U.stack{ key = "badge", w = 16, h = 16, radius = 8, fill = m.accent, align = "bottomTrailing", dx = 3, dy = 3,
                U.symbol{ name = m.symbol, size = 8, weight = "bold", color = m.onAccent or C.onAccent } } }
        -- The symbol on a tile the size of an app icon, with an app icon's corners (6 at 32 pt).
        else U.stack{ key = "mark", w = BANNER_ICON, h = BANNER_ICON, radius = 7,
            -- On dark glass the faint tile turns muddy: give it more of the accent.
            fill = colors.alpha(m.accent, if C.night then "47" else "2e"),
            U.symbol{ name = m.symbol, size = 18, weight = "semibold", color = m.accent } }
    local props = { key = "banner", gap = BANNER_GAP,
        appear = { opacity = 0, dy = -16, scale = 0.96, animate = MOTION },
        exit = { opacity = 0, dy = -10, animate = 0.18 },
        U.box{ key = "start", w = BANNER_PAD - BANNER_GAP, h = 1 },
        mark,
        U.column(lines),
    }
    return onLiquid(t, U.row, props, w, BANNER_H, BANNER_RADIUS)
end

-- The solid banner's text lines are at most this wide; the title's row has its symbol too.
local SOLID_TEXT_MAX = 320
local SOLID_TITLE_MAX = SOLID_TEXT_MAX - 19

-- The solid banner's width: padding, the accent bar, the icon when there is one, the lines.
local function solidBannerWidth(m): number
    local lines = math.max(19 + textWidth(m, { { m.title, 15, "bold" } }, SOLID_TITLE_MAX),
        textWidth(m, { { subtitleOf(m), 13 } }, SOLID_TEXT_MAX))
    return 2 * 12 + 4 + 12 + (if m.bundle then 38 + 12 else 0) + lines
end

-- Notification-style card: accent bar, big icon, two lines.
function LOOKS.banner(t, m)
    local U, C = t.ui, t.C
    local subtitle = subtitleOf(m)
    if C.style.liquidBlur then return glassBanner(t, m, subtitle) end
    -- center = false: a column centres its children by default; the title starts at the left.
    local lines = push({ key = "lines", gap = 3, align = "leading", center = false,
        U.row{ gap = 6,
            U.symbol{ name = m.symbol, size = 13, weight = "bold", color = m.ink or m.accent },
            U.text{ text = m.title, size = 15, weight = "bold", color = m.ink or m.accent, lines = 1, maxWidth = SOLID_TITLE_MAX } },
    }, if subtitle ~= "" then U.text{ text = subtitle, size = 13, color = C.text, lines = 1, maxWidth = SOLID_TEXT_MAX } else nil)
    return U.row, push({
        key = "banner", h = 64, gap = 12, pad = 12, radius = 16, fill = C.banner,
        border = C.bannerBorder, borderWidth = 1,
        shadow = C.shadowStrong, shadowRadius = 22, shadowOffset = { x = 0, y = 8 },
        appear = { opacity = 0, dy = -24, animate = SOFT },
        exit = { opacity = 0, dy = -18, animate = 0.18 },
        U.box{ key = "bar", w = 4, h = 40, radius = 2, fill = m.accent },
    }, icon(t, m, 38), U.column(lines))
end

-- The HUD's mark: the app's icon with the symbol as a badge, else the symbol, large.
-- `ink`: darker symbol color on a light solid card (nil on glass).
local function hudMark(t, m, ink: string?)
    local U, C = t.ui, t.C
    return if m.bundle
        then U.stack{ key = "mark", w = 52, h = 52,
            icon(t, m, 46),
            U.stack{ w = 22, h = 22, radius = 11, fill = m.accent, align = "bottomTrailing",
                U.symbol{ name = m.symbol, size = 11, weight = "bold", color = m.onAccent or C.onAccent } } }
        else U.symbol{ key = "mark", name = m.symbol, size = 40, weight = "semibold", color = ink or m.accent }
end

-- The solid style's HUD: an opaque card like its banner (even with a tint set by hand: on a card
-- this big any see-through lets text behind it be read), with the accent as a short bar along the
-- top (the banner has it down its side) and the title in the accent.
local function solidHud(t, m)
    local U, C = t.ui, t.C
    return U.stack, {
        key = "hud", w = 200, h = 150, radius = 16, align = "center",
        fill = colors.opaque(C.banner), border = C.bannerBorder, borderWidth = 1,
        shadow = C.shadowStrong, shadowRadius = 22, shadowOffset = { x = 0, y = 8 },
        appear = { opacity = 0, scale = 0.92, animate = SOFT },
        exit = { opacity = 0, scale = 0.96, animate = 0.18 },
        U.box{ key = "bar", w = 36, h = 4, radius = 2, fill = m.accent, align = "top", dy = 12 },
        U.column(push({
            key = "body", gap = 5, align = "center",
            hudMark(t, m, m.ink),
            U.text{ key = "label", text = m.title, size = 15, weight = "bold", color = m.ink or m.accent, lines = 1, maxWidth = 176 },
        }, body(t, m.text, 13, "regular", 176, if m.detail == "" then 2 else 1), muted(t, m.detail, 11, 176))),
    }
end

-- Big square HUD, like the macOS volume overlay, on native Liquid Glass (its size is fixed). As on
-- the other glass looks the text is plain; the accent is on the mark.
function LOOKS.hud(t, m)
    local U, C, MOTION = t.ui, t.C, t.C.style.motion
    if C.style.name == "solid" then return solidHud(t, m) end
    -- A stack around the column, so the content sits in the middle of the square, not at its top.
    return onLiquid(t, U.stack, {
        key = "hud",
        appear = { opacity = 0, scale = 0.8, animate = MOTION },
        exit = { opacity = 0, scale = 0.9, animate = 0.18 },
        U.column(push({
            key = "body", gap = 6, align = "center",
            hudMark(t, m),
            U.text{ key = "label", text = m.title, size = 16, weight = "semibold", color = C.text, lines = 1, maxWidth = 166 },
        }, body(t, m.text, 12, "regular", 166, if m.detail == "" then 2 else 1), muted(t, m.detail, 11, 166))),
    }, 200, 150, 28, "center")
end

-- Card heights of the looks, to check a window notice fits inside the window, and how wide
-- they can get at the most (looks.width gives a notice's own width).
looks.HEIGHT = { pill = PILL_H, glass = NOTICE_H, banner = 64, hud = 150 }
looks.MAX_WIDTH = { pill = rowWidth(PILL_PAD, PILL_GAP, { 20, 200, 260 }), glass = NOTICE_MAX, banner = BANNER_MAX, hud = 200 }

-- The look notice `look` is drawn with in style `C`: the solid style has only the banner and
-- the HUD, so it draws the glass and pill looks as its banner.
local function resolve(look: string, C): string
    if C.style.name == "solid" and (look == "glass" or look == "pill") then return "banner" end
    return look
end

-- The card height of `look` in style `C` for notice `m`: the glass look grows when the detail
-- needs its own line.
function looks.height(look: string, C, m): number
    look = resolve(look, C)
    if look == "glass" and m and select(2, glassLines(m)) ~= "" then return NOTICE_TALL_H end
    return looks.HEIGHT[look] or 64
end

-- The card width of `look` in style `C` for notice `m`, as the look draws it (the look's
-- widest without `m`), so a window notice can be kept from running off the display.
function looks.width(look: string, C, m): number
    look = resolve(look, C)
    if not m then return looks.MAX_WIDTH[look] or BANNER_MAX end
    if look == "pill" then return (pillSize(m)) end
    if look == "glass" then return (glassSize(m)) end
    if look == "banner" then
        return if C.style.liquidBlur then (glassBannerSize(m)) else solidBannerWidth(m)
    end
    return looks.MAX_WIDTH[look] or BANNER_MAX
end

-- The constructor and props of notice `m` in `look`. Errors if the look can't be built.
function looks.build(look: string, m, t)
    look = resolve(look, t.C)
    local make = LOOKS[look]
    if not make then error("unknown look " .. tostring(look)) end
    return make(t, m)
end

return looks
