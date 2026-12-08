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
check("var dark: dark", colors.pick({ ["signpost.theme"] = "dark" }) == colors.dark)
check("themed text is a palette role", colors.themed.text == "foreground")
-- Both sets name the same colors, so a look can't miss one.
for name in colors.dark do
    check("themed has " .. name, (colors.themed :: any)[name] ~= nil)
end
for name in colors.themed do
    -- Dark keeps the fixed hex accents, so it has no accent roles.
    check("dark has " .. name, name == "accents" or (colors.dark :: any)[name] ~= nil)
end

-- Tint: how much of the surface color covers the material.
check("default tint on themed surfaces", colors.themed.sheet == "surface/0.75", colors.themed.sheet)
check("glass takes less tint", colors.themed.glass == "surface/0.525", colors.themed.glass)
check("dark tint is a hex alpha, deeper in the dark", colors.dark.sheet == "#121317e5", colors.dark.sheet)
local opaque = colors.pick({ ["signpost.tint"] = "1" })
check("tint var: opaque surfaces", opaque.banner == "surface/1" and opaque.text == "foreground", opaque.banner)
check("tint var: same table each render", colors.pick({ ["signpost.tint"] = "1" }) == opaque)
check("tint var with dark theme", colors.pick({ ["signpost.theme"] = "dark", ["signpost.tint"] = "0" }).panel == "#12131700")
check("tint var clamped", colors.tint({ ["signpost.tint"] = "3" }) == 1)
check("bad tint var: default", colors.pick({ ["signpost.tint"] = "lots" }) == colors.themed)
check("Return row text reads on the accent", colors.themed.onAccent == "accentForeground")

-- Styles: glass by default, solid keeps the earlier look.
check("opaque", colors.opaque("#16171bf0") == "#16171bff" and colors.opaque("surface/0.95") == "surface"
    and colors.opaque("surface") == "surface")
check("default style: glass", colors.pick(nil).style.name == "glass")
check("unknown style: glass", colors.pick(nil, "neon") == colors.themed)
local solid = colors.pick(nil, "solid")
check("solid: the sheet's own opacity", solid.sheet == "surface/0.94", solid.sheet)
-- Solid pieces have no blur behind them, so they are opaque: any see-through shows the window's
-- own text and buttons between theirs.
local solidDark = colors.pick({ ["signpost.theme"] = "dark" }, "solid")
check("solid: opaque banner, chip, map and panel", solid.banner == "surface" and solid.overlay == "surface"
    and solid.panel == "surface" and solidDark.banner == "#16171bff" and solidDark.overlay == "#16171bff"
    and solidDark.panel == "#16171bff")
check("solid: solid panels, banner notices", solid.style.sheetMaterial == "popover"
    and solid.style.overlayMaterial == nil and solid.style.defaultLook == "banner")
check("solid: same table each render", colors.pick(nil, "solid") == solid)
check("solid dark: earlier hex", colors.pick({ ["signpost.theme"] = "dark" }, "solid").sheet == "#101114eb")
check("solid with tint: tinted", colors.pick({ ["signpost.tint"] = "0.5" }, "solid").sheet == "surface/0.5")
check("glass: overlays on glass", colors.themed.style.overlayMaterial == "glass" and colors.themed.overlay == colors.themed.glass)
check("isStyle", colors.isStyle("solid") and colors.isStyle("glass") and not colors.isStyle("x") and not colors.isStyle(nil))
local cg, gg = colors.make(nil, nil, "solid").style, colors.themed.style
for name in gg do
    check("solid style has " .. name, name == "overlayMaterial" or name == "blur"
        or name == "liquidBlur" or name == "sheetBlur" or name == "optics" or (cg :: any)[name] ~= nil)
end

-- Fine tuning: light rim on glass only, accents and the call dot follow the theme.
check("glass: rim on the edge", colors.themed.rim ~= nil and colors.themed.sheetBorder == colors.themed.rim)
check("solid: no rim", solid.rim == nil and solid.sheetBorder == "foreground/0.08")
check("themed accents are system colors", colors.themed.accents ~= nil and colors.themed.accents.amber == "orange"
    and solid.accents ~= nil and solid.accents.blue == "blue")
check("dark keeps hex accents", colors.dark.accents == nil and colors.dark.alert == "#ff453a")
check("themed call dot is the system red", colors.themed.alert == "red")
check("glass: stronger blur", colors.themed.style.blur == 30 and solid.style.blur == nil)

-- Native glass looks like macOS's tinted glass: the tint and a dark hairline cover the glass
-- (hiding its own bright rim), with a faint light hairline inside it, all round.
local o = colors.themed.style.optics
check("glass: optics", o ~= nil and o.rim == 0 and o.light.y < 0 and colors.themed.style.sheetBlur ~= nil)
local look = colors.liquidLook(colors.themed, "surface/0.3", 14)
check("liquidLook: tint on the cover, clear glass", look.cover == "surface/0.3" and look.fill == "#00000000"
    and look.blur == 14 and look.shadow == colors.themed.shadow and look.saturation == o.saturation)
check("liquidLook: hairline and sheen", look.edge == colors.themed.edge and look.sheen == colors.themed.rim
    and colors.themed.edge ~= nil and colors.dark.edge ~= nil)
local plain = colors.liquidLook(solid, "x", nil)
check("liquidLook without optics", plain.rim == nil and plain.saturation == nil and plain.edge == nil)

-- macOS's glass setting picks the tint when Signpost has none of its own.
check("fromGlass: Clear and Tinted ends", colors.fromGlass(0) == 0.2 and colors.fromGlass(1) == 0.85)
check("tint follows macOS glass", colors.tint({ ["signpost.glassTint"] = "0.85" }) == colors.fromGlass(0.85))
check("own tint wins over macOS glass", colors.tint({ ["signpost.tint"] = "0.3", ["signpost.glassTint"] = "1" }) == 0.3)
check("no tint at all", colors.tint({}) == nil and colors.tint(nil) == nil)
check("solid ignores macOS glass", colors.pick({ ["signpost.glassTint"] = "0" }, "solid").sheet == "surface/0.94"
    and colors.tint({ ["signpost.glassTint"] = "0" }, "solid") == nil)
check("solid takes a tint set by hand", colors.pick({ ["signpost.tint"] = "0.5", ["signpost.glassTint"] = "0" }, "solid").sheet
    == "surface/0.5")
check("glass tint picks the sheet", colors.pick({ ["signpost.glassTint"] = "0" }).sheet == "surface/0.2")

-- Dark mode: a deeper tint, more blur, the glass's own lit rim and a fainter inner hairline;
-- light mode keeps the rim off.
local night = colors.pick(nil, nil, "dark")
check("dark mode: own set", night == colors.themedDark and night ~= colors.themed)
check("dark mode: fainter inner hairline, same width", night.rim ~= colors.themed.rim
    and night.edgeWidth == colors.HAIRLINE and colors.themed.edgeWidth == colors.HAIRLINE)
check("dark mode with a tint: cached", colors.pick({ ["signpost.tint"] = "0.4" }, nil, "dark")
    == colors.pick({ ["signpost.tint"] = "0.4" }, nil, "dark"))
check("dark mode: deeper tint than light", night.sheet == "surface/0.9" and colors.themed.sheet == "surface/0.75"
    and night.glass == "surface/0.63" and colors.dark.glass == "#121317a1", night.sheet .. " " .. night.glass .. " " .. colors.dark.glass)
check("dark mode: a full tint stays a full tint", colors.pick({ ["signpost.tint"] = "1" }, nil, "dark").sheet == "surface/1")
local nightLook = colors.liquidLook(night, "x", 14)
check("dark mode: lit rim, more blur, own optics", nightLook.rim == colors.NIGHT_OPTICS.rim and nightLook.rim > 0
    and nightLook.blur == 14 * colors.NIGHT_BLUR and nightLook.saturation == colors.NIGHT_OPTICS.saturation
    and colors.liquidLook(colors.dark, "x", 14).rim == colors.NIGHT_OPTICS.rim)
check("light mode: rim off, blur as given", colors.liquidLook(colors.themed, "x", 14).rim == 0
    and colors.liquidLook(colors.themed, "x", 14).blur == 14
    and colors.liquidLook(colors.themed, "x", 14).saturation == colors.themed.style.optics.saturation)

check("theme alpha uses opacity syntax", colors.alpha("accent", "33") == "accent/0.2")
check("hex alpha keeps hex syntax", colors.alpha("#ffb340", "33") == "#ffb34033")

-- Contrast: what reads on an accent fill, and accent text on a light card (WCAG ratios).
local message = require("../shell/widgets/signpost/message")
check("contrast: white on black is 21", math.abs(colors.contrast("#ffffff", "#000000") - 21) < 0.01)
check("contrast: same is 1", colors.contrast("#ff9500", "#ff9500") == 1)
check("contrast: white on light orange is poor", colors.contrast("#ffffff", colors.LIGHT_ACCENTS.amber) < 3)
local sets = {
    ["glass light"] = colors.themed, ["glass dark"] = colors.themedDark, ["always dark"] = colors.dark,
    ["solid light"] = colors.make(nil, nil, "solid"), ["solid dark"] = colors.make(nil, nil, "solid", "dark"),
}
check("light mode is light", colors.themed.light and sets["solid light"].light and not colors.themedDark.light
    and not colors.dark.light and not sets["solid dark"].light)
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
        local buttonFill, buttonText = colors.accentButton(C, a.name, a.hex, drawn)
        local fillHex = if buttonFill == drawn then fill else buttonFill
        check("button: text reads (" .. label .. ")", colors.contrast(buttonText, fillHex) >= 4.5,
            colors.contrast(buttonText, fillHex))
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
