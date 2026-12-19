-- Run: tests/run.sh (or: luau tests/colors.test.luau)
local colors = require("../shell/widgets/signpost/colors")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

check("default: themed", colors.pick(nil) == colors.themed)
check("var unset: themed", colors.pick({}) == colors.themed)
check("themed text is a palette role", colors.themed.text == "foreground")
-- Light and dark mode name the same colors, so a look can't miss one.
for name in colors.themedDark do
    check("themed has " .. name, (colors.themed :: any)[name] ~= nil)
end
for name in colors.themed do
    check("dark mode has " .. name, (colors.themedDark :: any)[name] ~= nil)
end

-- Tint: how much of the surface color covers the material.
-- The sheet is dense text, so it keeps at least SHEET_TINT, more than the default.
check("default tint on themed surfaces", colors.themed.banner == "surface/0.75" and colors.themed.sheet == "surface/0.84",
    colors.themed.sheet)
check("glass takes less tint", colors.themed.glass == "surface/0.525", colors.themed.glass)
local tinted = colors.pick({ ["signpost.glassTint"] = "1" })
check("glass tint var: Tinted surfaces", tinted.banner == "surface/0.85" and tinted.text == "foreground", tinted.banner)
check("glass tint var: same table each render", colors.pick({ ["signpost.glassTint"] = "1" }) == tinted)
check("glass tint var clamped", colors.tint({ ["signpost.glassTint"] = "3" }) == colors.TINTED_TINT)
check("bad glass tint var: default", colors.pick({ ["signpost.glassTint"] = "lots" }) == colors.themed)
check("Return row text reads on the accent", colors.themed.onAccent == "accentForeground")

-- Styles: glass by default, solid keeps the earlier look.
check("default style: glass", colors.pick(nil).style.name == "glass")
check("unknown style: glass", colors.pick(nil, "neon") == colors.themed)
local solid = colors.pick(nil, "solid")
check("solid: the sheet's own opacity", solid.sheet == "surface/0.94", solid.sheet)
-- Solid pieces have no blur behind them, so they are opaque: any see-through shows the window's
-- own text and buttons between theirs.
check("solid: opaque banner and map", solid.banner == "surface" and solid.overlay == "surface")
check("solid: solid panels, banner notices", solid.style.sheetMaterial == "popover"
    and solid.style.defaultLook == "banner")
check("solid: same table each render", colors.pick(nil, "solid") == solid)
check("glass: overlays on glass", colors.themed.overlay == colors.themed.glass)
check("isStyle", colors.isStyle("solid") and colors.isStyle("glass") and not colors.isStyle("x") and not colors.isStyle(nil))
local cg, gg = colors.make(nil, "solid").style, colors.themed.style
for name in gg do
    check("solid style has " .. name, name == "blur"
        or name == "liquidBlur" or name == "sheetBlur" or name == "optics" or (cg :: any)[name] ~= nil)
end

-- Fine tuning: light rim on glass only, accents and the call dot follow the theme.
check("glass: rim on the edge", colors.themed.rim ~= nil and colors.themed.sheetBorder == colors.themed.rim)
check("solid: no rim", solid.rim == nil and solid.sheetBorder == "foreground/0.08")
check("themed accents are system colors", colors.themed.accents ~= nil and colors.themed.accents.amber == "orange"
    and solid.accents ~= nil and solid.accents.blue == "blue")
check("glass: stronger blur", colors.themed.style.blur == 30 and solid.style.blur == nil)

-- Native glass looks like macOS's tinted glass: the tint and a dark hairline cover the glass
-- (hiding its own bright rim), with a faint light hairline inside it, all round.
local o = colors.themed.style.optics
check("glass: optics", o ~= nil and o.rim == 0 and o.light.y < 0 and colors.themed.style.sheetBlur ~= nil)
local look = colors.liquidLook(colors.themed, "surface/0.3", 14)
check("liquidLook: tint on the cover, clear glass", look.cover == "surface/0.3" and look.fill == "#00000000"
    and look.blur == 14 and look.shadow == colors.themed.shadow and look.saturation == o.saturation)
check("liquidLook: hairline and sheen", look.edge == colors.themed.edge and look.sheen == colors.themed.rim
    and colors.themed.edge ~= nil and colors.themedDark.edge ~= nil)
local plain = colors.liquidLook(solid, "x", nil)
check("liquidLook without optics", plain.rim == nil and plain.saturation == nil and plain.edge == nil)

-- macOS's glass setting picks the tint.
check("fromGlass: Clear and Tinted ends", colors.fromGlass(0) == 0.2 and colors.fromGlass(1) == 0.85)
check("tint follows macOS glass", colors.tint({ ["signpost.glassTint"] = "0.85" }) == colors.fromGlass(0.85))
check("no tint at all", colors.tint({}) == nil and colors.tint(nil) == nil)
check("solid ignores macOS glass", colors.pick({ ["signpost.glassTint"] = "0" }, "solid").sheet == "surface/0.94"
    and colors.tint({ ["signpost.glassTint"] = "0" }, "solid") == nil)
check("glass tint picks the banner", colors.pick({ ["signpost.glassTint"] = "0" }).banner == "surface/0.2")
-- The sheet is dense text: Clear glass would let the windows behind read through it.
check("sheet keeps a floor tint", colors.pick({ ["signpost.glassTint"] = "0" }).sheet == "surface/" .. colors.SHEET_TINT.light
    and colors.pick({ ["signpost.glassTint"] = "1" }).sheet ~= "surface/" .. colors.SHEET_TINT.light)

-- Dark mode: a deeper tint, more blur, the glass's own lit rim and a fainter inner hairline;
-- light mode keeps the rim off.
local night = colors.pick(nil, nil, "dark")
check("dark mode: own set", night == colors.themedDark and night ~= colors.themed)
check("dark mode: fainter inner hairline", night.rim ~= colors.themed.rim)
check("dark mode with a tint: cached", colors.pick({ ["signpost.glassTint"] = "0.4" }, nil, "dark")
    == colors.pick({ ["signpost.glassTint"] = "0.4" }, nil, "dark"))
check("dark mode: deeper tint than light", night.sheet == "surface/0.92" and colors.themed.sheet == "surface/0.84"
    and night.glass == "surface/0.63", night.sheet .. " " .. night.glass)
check("dark mode: a deeper tint stops at full", colors.pick({ ["signpost.glassTint"] = "1" }, nil, "dark").sheet == "surface/1")
local nightLook = colors.liquidLook(night, "x", 14)
check("dark mode: lit rim, more blur, own optics", nightLook.rim == colors.NIGHT_OPTICS.rim and nightLook.rim > 0
    and nightLook.blur == 14 * colors.NIGHT_BLUR and nightLook.saturation == colors.NIGHT_OPTICS.saturation
    and colors.liquidLook(colors.themedDark, "x", 14).rim == colors.NIGHT_OPTICS.rim)
check("light mode: rim off, blur as given", colors.liquidLook(colors.themed, "x", 14).rim == 0
    and colors.liquidLook(colors.themed, "x", 14).blur == 14
    and colors.liquidLook(colors.themed, "x", 14).saturation == colors.themed.style.optics.saturation)

-- The sheet's pieces: cards with no fill of their own on glass (menu sections), a white-ish
-- field with a faint dark edge on light glass, the kit's #1E1E1E field on dark glass.
local day, dark = colors.themed, colors.themedDark
-- Key caps are a faint grey on the white cards, so they don't vanish into them.
check("light glass: grey caps on white", string.sub(day.cap, 1, 7) == "#000000")
check("glass: cards without fill", day.card == "#00000000" and dark.card == "#00000000", day.card)
check("light glass: white pieces", string.sub(day.field, 1, 7) == "#ffffff" and string.sub(day.tag, 1, 7) == "#ffffff", day.field)
check("light glass: dark hairlines", string.sub(day.capBorder, 1, 7) == "#000000"
    and string.sub(day.cardBorder, 1, 7) == "#000000" and string.sub(day.fieldBorder, 1, 7) == "#000000")
check("dark glass: kit search field", dark.field == "#1e1e1ee6" and dark.fieldBorder == "#ffffff10" and dark.sheetShadow == "#0000007a"
    and dark.tag == "foreground/0.07", dark.field)
check("solid: cap hairline", solid.capBorder == "foreground/0.10")
-- Concentric: the sheet's radius is its padding plus the cards' and the header capsules' radius.
local gs = colors.themed.style
check("glass: concentric sheet", gs.sheetRadius == gs.sheetPad + gs.fieldRadius, gs.sheetRadius)
check("glass: no card outlines, solid keeps them", not gs.cardOutline and solid.style.cardOutline
    and solid.style.cardBorderWidth == 1)
check("dark mode: calm backdrop saturation", colors.NIGHT_OPTICS.saturation > 1 and colors.NIGHT_OPTICS.saturation <= 1.2)

check("theme alpha uses opacity syntax", colors.alpha("accent", "33") == "accent/0.2")
check("hex alpha keeps hex syntax", colors.alpha("#ffb340", "33") == "#ffb34033")

-- Contrast: what reads on an accent fill, and accent text on a light card (WCAG ratios).
local message = require("../shell/widgets/signpost/message")
check("contrast: white on black is 21", math.abs(colors.contrast("#ffffff", "#000000") - 21) < 0.01)
check("contrast: same is 1", colors.contrast("#ff9500", "#ff9500") == 1)
check("contrast: white on light orange is poor", colors.contrast("#ffffff", colors.LIGHT_ACCENTS.amber) < 3)
local sets = {
    ["glass light"] = colors.themed, ["glass dark"] = colors.themedDark,
    ["solid light"] = colors.make(nil, "solid"), ["solid dark"] = colors.make(nil, "solid", "dark"),
}
check("light mode is light", colors.themed.light and sets["solid light"].light and not colors.themedDark.light
    and not sets["solid dark"].light)
-- Light surfaces the accent text sits on: white, and macOS's light window grey.
local LIGHT_SURFACES = { "#ffffff", "#ececec" }
local accents: { { name: string?, hex: string } } = {}
for name, a in message.ACCENTS do table.insert(accents, { name = name, hex = a.hex }) end
for _, hex in { "#ffcc00", "#00c7be", "#5856d6" } do table.insert(accents, { name = nil, hex = hex }) end
for setName, C in sets do
    for _, a in accents do
        local label = setName .. " " .. (a.name or a.hex)
        local fill = colors.accentHex(C, a.name, a.hex)
        local on = colors.onAccentFor(C, a.name, a.hex)
        check("on accent: symbol reads (" .. label .. ")", colors.contrast(on, fill) >= 3, colors.contrast(on, fill))
        local drawn = if a.name and C.accents then C.accents[a.name] else a.hex
        local ink = colors.accentText(C, a.name, a.hex, drawn)
        if C.light then
            for _, surface in LIGHT_SURFACES do
                check("accent text reads on " .. surface .. " (" .. label .. ")", colors.contrast(ink, surface) >= 3,
                    colors.contrast(ink, surface))
            end
        else
            check("accent text: as drawn in dark mode (" .. label .. ")", ink == drawn)
        end
    end
end
check("light amber and green: dark symbol", colors.onAccentFor(colors.themed, "amber", message.ACCENTS.amber.hex) == colors.DARK_INK
    and colors.onAccentFor(colors.themed, "green", message.ACCENTS.green.hex) == colors.DARK_INK)
check("light blue: white symbol", colors.onAccentFor(colors.themed, "blue", message.ACCENTS.blue.hex) == colors.WHITE)
check("darkenFor keeps a color that already reads", colors.darkenFor("#000000", 4.5) == "#000000")

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: colors")
