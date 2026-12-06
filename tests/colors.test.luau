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

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: colors")
