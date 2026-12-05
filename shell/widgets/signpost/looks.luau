--!nonstrict
-- The notice looks (pill, glass, banner, chip, hud). Each builds from `t`, the tree being built:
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

local function icon(t, m, size: number)
    local U = t.ui
    if not m.bundle then return nil end
    return U.icon{ key = "icon", app = m.bundle, w = size, h = size, placeholder = "app.dashed" }
end

local function muted(t, text: string, size: number, maxWidth: number)
    local U, C = t.ui, t.C
    if text == "" then return nil end
    return U.text{ key = "detail", text = text, size = size, color = C.muted, maxWidth = maxWidth }
end

local function body(t, text: string, size: number, weight: string, maxWidth: number)
    local U, C = t.ui, t.C
    if text == "" then return nil end
    return U.text{ key = "text", text = text, size = size, weight = weight, color = C.text, maxWidth = maxWidth }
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
local PLACING = { "key", "align", "dx", "dy", "appear", "exit", "onClick", "decorative" }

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

-- A frosted look on native glass, so the windows behind are blurred (a frosted material only
-- blurs Signpost's own layers): the piece's own fill, outline and shadow move onto the glass
-- cover. `props` are a frosted look's; w × h is its size. Used by the solid style's see-through
-- looks and by the pill in either style.
-- `base`: a tint on the glass itself, under the piece's own fill.
local function onNative(t, build, props, w: number, h: number, align: string?, base: string?)
    local C = t.C
    local look = { fill = base or "#00000000", cover = props.fill, edge = props.border, edgeWidth = props.borderWidth,
        blur = C.style.nativeBlur or C.style.liquidBlur, shadow = props.shadow or "#00000000",
        shadowRadius = if props.shadowRadius then math.min(props.shadowRadius, 20) else nil,
        shadowOffset = props.shadowOffset }
    local radius = props.radius
    for _, k in { "material", "fill", "border", "borderWidth", "shadow", "shadowRadius", "shadowOffset", "radius" } do
        props[k] = nil
    end
    return onLiquid(t, build, props, w, h, radius, align, look)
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

-- Dark capsule with an accent outline.
function LOOKS.pill(t, m)
    local U, C, MOTION = t.ui, t.C, t.C.style.motion
    local props = push({
        key = "pill", h = 44, gap = 10, pad = 12, radius = 22,
        material = "popover", fill = C.pill, border = m.accent, borderWidth = 1.5,
        shadow = C.shadow, shadowRadius = 18, shadowOffset = { x = 0, y = 6 },
        appear = { opacity = 0, dy = -14, scale = 0.92, animate = MOTION },
        exit = { opacity = 0, dy = -10, animate = 0.16 },
    }, icon(t, m, 26),
        U.symbol{ key = "symbol", name = m.symbol, size = 15, weight = "semibold", color = m.accent, w = 18 },
        U.text{ key = "label", text = m.title, size = 14, weight = "bold", color = m.accent, lines = 1, maxWidth = 200 },
        body(t, m.text, 14, "medium", 200),
        muted(t, m.detail, 12, 220))
    local w = rowWidth(12, 10, {
        if m.bundle then 26 else nil, 18,
        textWidth(m, { { m.title, 14, "bold" } }, 200),
        if m.text ~= "" then textWidth(m, { { m.text, 14, "medium" } }, 200) else nil,
        if m.detail ~= "" then textWidth(m, { { m.detail, 12 } }, 220) else nil,
    })
    return onNative(t, U.row, props, w, 44)
end

-- Solid style's glass: frosted, no outline, coloured glow; the title sits in a tinted badge.
local function solidGlass(t, m)
    local U, C, MOTION = t.ui, t.C, t.C.style.motion
    local props = push({
        key = "glass", h = 50, gap = 12, pad = 10, radius = 25,
        material = "glass", fill = C.glass,
        shadow = colors.alpha(m.accent, "73"), shadowRadius = 26, shadowOffset = { x = 0, y = 4 },
        appear = { opacity = 0, scale = 0.85, dy = -6, animate = MOTION },
        exit = { opacity = 0, scale = 0.94, animate = 0.18 },
    }, icon(t, m, 30),
        U.row{ key = "badge", h = 28, gap = 6, pad = 10, radius = 14, fill = colors.alpha(m.accent, "33"),
            U.symbol{ name = m.symbol, size = 13, weight = "bold", color = m.accent, w = 16 },
            U.text{ text = m.title, size = 13, weight = "bold", color = m.accent, lines = 1, maxWidth = 200 } },
        body(t, m.text, 15, "semibold", 200),
        muted(t, m.detail, 12, 200),
        U.box{ key = "end", w = 2, h = 1 })
    local w = rowWidth(10, 12, {
        if m.bundle then 30 else nil,
        rowWidth(10, 6, { 16, textWidth(m, { { m.title, 13, "bold" } }, 200) }),
        if m.text ~= "" then textWidth(m, { { m.text, 15, "semibold" } }, 200) else nil,
        if m.detail ~= "" then textWidth(m, { { m.detail, 12 } }, 200) else nil,
        2,
    })
    return onNative(t, U.row, props, w, 50, nil, C.glassBase)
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
function LOOKS.glass(t, m)
    local U, C, MOTION = t.ui, t.C, t.C.style.motion
    if C.style.name == "solid" then return solidGlass(t, m) end
    local markW = NOTICE_MARK_W
    local chrome = 2 * NOTICE_PAD + markW + 12
    local second, third = glassLines(m)
    local textW = textWidth(m, { { m.title, 13, "semibold" }, { second, 12 }, { third, 11 } }, NOTICE_TEXT_MAX)
    local w = math.clamp(chrome + textW, NOTICE_MIN, NOTICE_MAX)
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
                U.symbol{ name = m.symbol, size = 8, weight = "bold", color = C.onAccent } } }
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

-- The glass style's banner, like a macOS notification on native glass: the app's icon (or the
-- symbol), a bold title and the text below it; accent only on the symbol,
-- which sits as a badge on the app's icon.
local BANNER_H, BANNER_MAX = 64, 420
local function glassBanner(t, m, subtitle: string)
    local U, C, MOTION = t.ui, t.C, t.C.style.motion
    local markW = 38
    local chrome = 2 * 14 + markW + 12
    local textW = textWidth(m, { { m.title, 13, "semibold" }, { subtitle, 13 } }, BANNER_MAX - chrome - 20)
    local w = math.max(240, chrome + textW + 20)
    local lines = push({ key = "lines", gap = 2, align = "leading", center = false, w = w - chrome,
        U.text{ key = "title", text = m.title, size = 13, weight = "semibold", color = C.text, lines = 1,
            maxWidth = textW },
    }, if subtitle ~= "" then U.text{ key = "subtitle", text = subtitle, size = 13, color = C.text, lines = 1,
        maxWidth = textW } else nil)
    local mark = if m.bundle
        then U.stack{ key = "mark", w = markW, h = markW,
            icon(t, m, 36),
            U.stack{ key = "badge", w = 18, h = 18, radius = 9, fill = m.accent, align = "bottomTrailing", dx = 3, dy = 3,
                U.symbol{ name = m.symbol, size = 9, weight = "bold", color = C.onAccent } } }
        else U.stack{ key = "mark", w = markW, h = markW, radius = 9,
            -- On dark glass the faint tile turns muddy: give it more of the accent.
            fill = colors.alpha(m.accent, if C.night then "47" else "2e"),
            U.symbol{ name = m.symbol, size = 18, weight = "semibold", color = m.accent } }
    local props = { key = "banner", gap = 12,
        appear = { opacity = 0, dy = -16, scale = 0.96, animate = MOTION },
        exit = { opacity = 0, dy = -10, animate = 0.18 },
        U.box{ key = "start", w = 14 - 12, h = 1 },
        mark,
        U.column(lines),
    }
    return onLiquid(t, U.row, props, w, BANNER_H, 18)
end

-- Notification-style card: accent bar, big icon, two lines.
function LOOKS.banner(t, m)
    local U, C = t.ui, t.C
    local subtitle = if m.text ~= "" and m.detail ~= "" then m.text .. " · " .. m.detail
        else if m.text ~= "" then m.text else m.detail
    if C.style.liquidBlur then return glassBanner(t, m, subtitle) end
    -- center = false: a column centres its children by default; the title starts at the left.
    local lines = push({ key = "lines", gap = 3, align = "leading", center = false,
        U.row{ gap = 6,
            U.symbol{ name = m.symbol, size = 13, weight = "bold", color = m.accent },
            U.text{ text = m.title, size = 15, weight = "bold", color = m.accent } },
    }, if subtitle ~= "" then U.text{ text = subtitle, size = 13, color = C.text, maxWidth = 320 } else nil)
    return U.row, push({
        key = "banner", h = 64, gap = 12, pad = 12, radius = 16, fill = C.banner,
        border = C.bannerBorder, borderWidth = 1,
        shadow = C.shadowStrong, shadowRadius = 22, shadowOffset = { x = 0, y = 8 },
        appear = { opacity = 0, dy = -24, animate = SOFT },
        exit = { opacity = 0, dy = -18, animate = 0.18 },
        U.box{ key = "bar", w = 4, h = 40, radius = 2, fill = m.accent },
    }, icon(t, m, 38), U.column(lines))
end

-- Small and quiet: a dot and one line of text.
function LOOKS.chip(t, m)
    local U, C, MOTION = t.ui, t.C, t.C.style.motion
    local line = if m.text ~= "" then m.title .. " · " .. m.text else m.title
    if m.detail ~= "" then line ..= " · " .. m.detail end
    local props = {
        key = "chip", h = 28, gap = 7, pad = 10, radius = 14, fill = C.chip,
        appear = { opacity = 0, scale = 0.9, animate = MOTION },
        exit = { opacity = 0, animate = 0.14 },
        U.box{ key = "dot", w = 8, h = 8, radius = 4, fill = m.accent },
        U.text{ key = "text", text = line, size = 12, weight = "semibold", color = C.text, maxWidth = 360, lines = 1 },
    }
    -- On native glass: padding, dot and gap, then the text, measured.
    local w = 2 * 10 + 8 + 7 + textWidth(m, { { line, 12, "semibold" } }, 360)
    if C.style.nativeBlur then return onNative(t, U.row, props, w, 28) end
    props.fill, props.radius, props.pad = nil, nil, nil
    table.insert(props, 1, U.box{ key = "start", w = 10 - 7, h = 1 })
    props[#props + 1] = U.box{ key = "end", w = 10 - 7, h = 1 }
    return onLiquid(t, U.row, props, w, 28, 14)
end

-- Big square HUD, like the macOS volume overlay.
local function frostedHud(t, m)
    local U, C, MOTION = t.ui, t.C, t.C.style.motion
    local mark = if m.bundle
        then U.stack{ key = "mark", w = 52, h = 52,
            icon(t, m, 46),
            U.stack{ w = 22, h = 22, radius = 11, fill = m.accent, align = "bottomTrailing",
                U.symbol{ name = m.symbol, size = 11, weight = "bold", color = C.onAccent } } }
        else U.symbol{ key = "mark", name = m.symbol, size = 40, weight = "semibold", color = m.accent }
    -- A stack around the column, so the content sits in the middle of the square, not at its top.
    return U.stack, {
        key = "hud", w = 200, h = 150, radius = 22, align = "center",
        material = "popover", fill = C.hud,
        shadow = C.shadowStrong, shadowRadius = 24, shadowOffset = { x = 0, y = 8 },
        appear = { opacity = 0, scale = 0.8, animate = MOTION },
        exit = { opacity = 0, scale = 0.9, animate = 0.18 },
        U.column(push({
            key = "body", gap = 6, align = "center",
            mark,
            U.text{ key = "label", text = m.title, size = 16, weight = "bold", color = m.accent },
        }, body(t, m.text, 12, "regular", 166), muted(t, m.detail, 11, 166))),
    }
end

-- The glass style's HUD sits on native Liquid Glass: its size is fixed.
function LOOKS.hud(t, m)
    local C = t.C
    local build, props = frostedHud(t, m)
    if C.style.nativeBlur then return onNative(t, build, props, props.w, props.h, "center") end
    local w, h, radius = props.w, props.h, props.radius
    props.material, props.fill, props.radius = nil, nil, nil
    props.shadow, props.shadowRadius, props.shadowOffset = nil, nil, nil
    return onLiquid(t, build, props, w, h, radius, "center")
end

-- The look and style the widget keeps, read from the store once and then kept in ctx.state

-- Card heights of the looks, to check a window notice fits inside the window, and about how
-- wide they are at the least, to check the window has room for one across.
looks.HEIGHT = { pill = 44, glass = NOTICE_H, banner = 64, chip = 28, hud = 150 }
looks.WIDTH = { pill = 220, glass = NOTICE_MIN, banner = 240, chip = 140, hud = 200 }

-- The card height of `look` in style `C` for notice `m`: the solid style's glass look is a little
-- taller, and the glass style's grows when the detail needs its own line.
function looks.height(look: string, C, m): number
    if look == "glass" and C.style.name == "solid" then return 50 end
    if look == "glass" and m and select(2, glassLines(m)) ~= "" then return NOTICE_TALL_H end
    return looks.HEIGHT[look] or 64
end

-- The constructor and props of notice `m` in `look`. Errors if the look can't be built.
function looks.build(look: string, m, t)
    local make = LOOKS[look]
    if not make then error("unknown look " .. tostring(look)) end
    return make(t, m)
end

return looks
