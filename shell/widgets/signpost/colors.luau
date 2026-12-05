--!strict
-- Signpost's colors and style. `themed` uses the shell palette's roles, so notices, the sheet,
-- the column map and the meeting chip follow the theme and macOS light/dark like OmniWM's own
-- widgets. `dark` is the original always-dark look (setup{ followAppearance = false }).
-- Two styles: "glass" (default) puts every surface on Liquid Glass or a frosted material, with
-- `tint` (0–1, setup{ tint = … }) for how much of the theme's surface color covers it: 0 shows
-- the bare blur, 1 is solid. "solid" is Signpost's earlier look: solid panels, accent titles.
-- Notice accents and the call dot stay fixed: they carry meaning. Pure; tested by
-- tests/colors.test.luau.

local message = require("./message")

local colors = {}

colors.DEFAULT_TINT = 0.75
-- Width of the hairlines around glass pieces: one pixel on a Retina display, as macOS draws them.
colors.HAIRLINE = 0.5

-- What differs between the styles besides color: materials, sheet geometry and motion.
export type Style = {
    name: string,
    defaultLook: string, -- notice look when none was picked
    sheetMaterial: string, -- the cheat sheet
    overlayMaterial: string?, -- column map, meeting chip, component panel
    sheetPad: number, sheetRadius: number, sheetGap: number, gap: number,
    cardRadius: number, fieldRadius: number, activeBorder: number,
    sheetShadowRadius: number, sheetShadowY: number, sheetBounce: number,
    accentTitles: boolean, -- every card title in the accent, not only the active card's
    cardOutline: boolean, -- cards have an outline (else only their faint fill sets them apart)
    returnFill: boolean, -- the row Return runs is filled with the accent (else tinted)
    motion: { response: number, bounce: number },
    blur: number?, -- blur radius of the frosted surfaces (nil: OmniShell's own, 20)
    liquidBlur: number?, -- native Liquid Glass (liquid.luau) on fixed-size pieces, with this blur; nil: none
    nativeBlur: number?, -- solid style: its see-through notices (pill, glass, chip, HUD) on native glass with this blur
    sheetBlur: number?, -- the sheet on native Liquid Glass, with this blur (a big surface needs more)
    optics: Optics?, -- how native Liquid Glass catches the light
}

-- Native glass optics (ui.glass): `saturation` of the colors behind (1 is neutral), `rim` its
-- bright edge (OmniShell's default is 0.1), `light` where it comes from (x −1 left … 1 right,
-- y −1 top … 1 bottom). Signpost covers the glass with its tint (colors.liquidLook), so the rim
-- stays off. As on macOS's own notifications, the edge is two quiet hairlines (half a point): a
-- faint light one inside, all the way round, and a soft dark one outside. No bright top gloss.
export type Optics = { saturation: number, rim: number, light: { x: number, y: number } }

export type Colors = {
    text: string, muted: string, hyper: string, onAccent: string,
    -- notices
    pill: string, glass: string, banner: string, bannerBorder: string, chip: string, hud: string,
    shadow: string, shadowStrong: string,
    -- sheet
    sheet: string, sheetBorder: string, sheetShadow: string, cap: string, card: string, cardBorder: string,
    hover: string, field: string, fieldBorder: string, esc: string, tag: string,
    -- column map, meeting chip, component panel
    segment: string, segmentView: string, segmentDim: string, segmentTabs: string, overlay: string, panel: string,
    glassBase: string?, -- solid style: the tint under its glass look's veil, so text behind stays blurred out
    rim: string?, -- light edge on glass surfaces (glass style only)
    edgeWidth: number?, -- width of `edge` (glass style)
    night: boolean?, -- glass style in dark mode (or the always-dark theme)
    veil: string?, -- glass style: a faint light layer over the whole piece in dark mode, so it stands
                   -- off dark windows the way macOS's dark glass does (clear in light mode)
    edge: string?, -- dark hairline around native glass pieces (glass style only)
    alert: string, -- the meeting chip's call dot
    accents: { [string]: string }?, -- notice accent names to palette roles, so they adapt to light mode
    style: Style,
}

local STYLES: { [string]: Style } = {
    glass = {
        name = "glass", defaultLook = "glass",
        sheetMaterial = "glass", overlayMaterial = "glass",
        -- Concentric corners: the sheet's radius is its padding plus the cards' radius.
        sheetPad = 14, sheetRadius = 30, sheetGap = 14, gap = 12, cardRadius = 16, fieldRadius = 16, activeBorder = 1,
        sheetShadowRadius = 24, sheetShadowY = 8, sheetBounce = 0.05,
        accentTitles = false, cardOutline = false, returnFill = true,
        motion = { response = 0.32, bounce = 0.08 },
        blur = 30,
        liquidBlur = 14,
        sheetBlur = 32,
        optics = { saturation = 1.1, rim = 0, light = { x = 0, y = -1 } },
    },
    solid = {
        name = "solid", defaultLook = "pill",
        sheetMaterial = "popover", overlayMaterial = nil,
        sheetPad = 20, sheetRadius = 24, sheetGap = 16, gap = 14, cardRadius = 14, fieldRadius = 12, activeBorder = 1.5,
        sheetShadowRadius = 30, sheetShadowY = 10, sheetBounce = 0.1,
        accentTitles = true, cardOutline = true, returnFill = false,
        motion = { response = 0.34, bounce = 0.18 },
        nativeBlur = 14,
    },
}
-- The style names, sorted. The config half (options.luau) keeps its own copy;
-- tests/message.test.luau checks it against this one.
colors.STYLE_NAMES = {} :: { string }
for name in STYLES do
    table.insert(colors.STYLE_NAMES, name)
end
table.sort(colors.STYLE_NAMES)

-- Hex colors take an alpha byte; palette roles take a decimal opacity.
function colors.alpha(color: string, alpha: string): string
    if string.sub(color, 1, 1) == "#" then return string.sub(color, 1, 7) .. alpha end
    return color .. "/" .. tostring((tonumber(alpha, 16) or 255) / 255)
end

-- `color` at opacity `o` (0–1).
local function over(color: string, o: number): string
    o = math.clamp(o, 0, 1)
    if string.sub(color, 1, 1) == "#" then
        return string.sub(color, 1, 7) .. string.format("%02x", math.floor(o * 255 + 0.5))
    end
    return color .. "/" .. tostring(math.floor(o * 1000 + 0.5) / 1000)
end

-- Surfaces that take the tint; glass (and, in the glass style, the small overlays) take less
-- of it so they still read as glass.
local SURFACES = { "pill", "banner", "chip", "hud", "sheet", "overlay", "panel" }
local GLASS_SHARE = 0.7

-- The system colors behind the notice accents (message.luau owns the accents).
local ACCENT_ROLES: { [string]: string } = {}
for name, accent in message.ACCENTS do
    ACCENT_ROLES[name] = accent.role
end

-- Glass style --------------------------------------------------------------------------

colors.CLEAR = "#00000000"
-- The dark-mode veil: a light wash over the glass and its content (white text stays white).
colors.NIGHT_VEIL = "#ffffff0a"
-- Dark mode: how much of the tint is kept, and the glass optics (colors behind kept vivid, and
-- its own bright rim lit from above, showing through the lighter tint).
colors.NIGHT_TINT = 0.8
colors.NIGHT_OPTICS = { saturation = 1.4, rim = 0, light = { x = 0, y = -1 } }

local GLASS_DARK = {
    text = "#f2f2f4", muted = "#a7a9b2", hyper = "#ffb340", onAccent = "#1c1c1e",
    bannerBorder = "#ffffff14", shadow = "#00000040", shadowStrong = "#00000059",
    sheetBorder = "#ffffff1a", sheetShadow = "#00000059", cap = "#ffffff1f", card = "#ffffff0d",
    cardBorder = "#ffffff0f", hover = "#ffffff14", field = "#ffffff12", fieldBorder = "#ffffff1a", esc = "#ffffff14",
    tag = "#ffffff0d",
    segment = "#f2f2f4", segmentView = "#ffffffa6", segmentDim = "#ffffff4d", segmentTabs = "#ffffff8c",
}

local GLASS_THEMED = {
    text = "foreground", muted = "secondaryForeground", hyper = "accent", onAccent = "accentForeground",
    bannerBorder = "foreground/0.08", shadow = "shadow/0.25", shadowStrong = "shadow/0.32",
    sheetBorder = "foreground/0.1", sheetShadow = "shadow/0.32", cap = "foreground/0.12",
    card = "foreground/0.05", cardBorder = "foreground/0.06", hover = "foreground/0.08", field = "foreground/0.07",
    fieldBorder = "foreground/0.1", esc = "foreground/0.08", tag = "foreground/0.06",
    segment = "foreground", segmentView = "foreground/0.65", segmentDim = "foreground/0.3", segmentTabs = "foreground/0.55",
}

-- Solid style: the earlier palettes, as they were ----------------------------------------

local SOLID_DARK = {
    text = "#f2f2f4", muted = "#a7a9b2", hyper = "#ffb340", onAccent = "#ffffff",
    pill = "#121317d9", glass = "#ffffff10", banner = "#16171bf0", bannerBorder = "#ffffff14", chip = "#000000b3",
    hud = "#121317e6", shadow = "#00000066", shadowStrong = "#00000080",
    sheet = "#101114eb", sheetBorder = "#ffffff12", sheetShadow = "#00000099", cap = "#ffffff1f", card = "#ffffff08",
    cardBorder = "#ffffff0f", hover = "#ffffff14", field = "#ffffff10", fieldBorder = "#ffffff1f", esc = "#ffffff14",
    tag = "#ffffff0d",
    segment = "#f2f2f4", segmentView = "#ffffffa6", segmentDim = "#ffffff4d", segmentTabs = "#ffffff8c", overlay = "#000000b3", panel = "#121317f2",
    glassBase = "#12131766",
}

local SOLID_THEMED = {
    text = "foreground", muted = "secondaryForeground", hyper = "accent", onAccent = "#ffffff",
    pill = "surface/0.88", glass = "foreground/0.06", banner = "surface/0.95", bannerBorder = "foreground/0.08",
    chip = "surface/0.85", hud = "surface/0.92", shadow = "shadow/0.35", shadowStrong = "shadow/0.45",
    sheet = "surface/0.94", sheetBorder = "foreground/0.08", sheetShadow = "shadow/0.5", cap = "foreground/0.12",
    card = "foreground/0.03", cardBorder = "foreground/0.06", hover = "foreground/0.08", field = "foreground/0.06",
    fieldBorder = "foreground/0.12", esc = "foreground/0.08", tag = "foreground/0.05",
    segment = "foreground", segmentView = "foreground/0.65", segmentDim = "foreground/0.3", segmentTabs = "foreground/0.55", overlay = "surface/0.85",
    panel = "surface/0.95", glassBase = "surface/0.4",
}

-- A set of colors for `theme` ("dark" or nil), `tint` (nil: the style's own), `style`
-- ("glass" or "solid"; anything else is glass) and macOS's `appearance` ("dark" or nil).
function colors.make(theme: string?, tint: number?, style: string?, appearance: string?): Colors
    local s = STYLES[style or "glass"] or STYLES.glass
    local dark = theme == "dark"
    local surface = if dark then "#121317" else "surface"
    local out: { [string]: any }
    if s.name == "solid" then
        out = table.clone(if dark then SOLID_DARK else SOLID_THEMED)
        -- Solid keeps its own opacities unless a tint is set.
        if tint ~= nil then
            for _, name in SURFACES do
                out[name] = over(surface, tint)
            end
        end
    else
        local t = math.clamp(tint or colors.DEFAULT_TINT, 0, 1)
        -- macOS's dark glass lets more of what's behind show through (it takes on its color):
        -- in dark mode the tint covers less.
        if dark or appearance == "dark" then t *= colors.NIGHT_TINT end
        out = table.clone(if dark then GLASS_DARK else GLASS_THEMED)
        for _, name in SURFACES do
            out[name] = over(surface, t)
        end
        out.glass = over(surface, t * GLASS_SHARE)
        out.overlay = out.glass
    end
    if s.name == "glass" then
        -- On dark windows a dark tint alone reads as a murky slab. In dark mode, as macOS's own
        -- notifications: a lighter, more see-through tint that keeps the colors behind it, a
        -- faint light veil, the glass's own top-lit rim, and only a soft hairline around it.
        local night = dark or appearance == "dark"
        out.rim = if night then "#ffffff0d" else "#ffffff1f"
        out.edge = if night then "#00000073" else "shadow/0.3"
        out.veil = if night then colors.NIGHT_VEIL else colors.CLEAR
        out.night = night
        -- The glass's own edge catches the light in a line about a point wide; under the lighter
        -- dark-mode tint it shows as a glossy rim, so the dark hairline is a full point there.
        out.edgeWidth = if night then 2 else colors.HAIRLINE
        out.sheetBorder = out.rim
    end
    out.alert = if dark then "#ff453a" else "red"
    out.accents = if dark then nil else ACCENT_ROLES
    out.style = s
    return (out :: any) :: Colors
end

colors.dark = colors.make("dark")
colors.themed = colors.make(nil)
colors.themedDark = colors.make(nil, nil, nil, "dark")

-- The look liquid.luau takes: `fill` and `blur` for the piece, shadow and optics from the style.
function colors.liquidLook(c: Colors, fill: string, blur: number?)
    local o = if c.night and c.style.optics then colors.NIGHT_OPTICS else c.style.optics
    return { fill = "#00000000", cover = fill, veil = c.veil, edge = c.edge, edgeWidth = c.edgeWidth, sheen = c.rim, shadow = c.shadow, blur = blur,
        saturation = o and o.saturation, rim = o and o.rim, light = o and o.light }
end

function colors.isStyle(name: any): boolean
    return type(name) == "string" and STYLES[name] ~= nil
end

-- macOS's Liquid Glass setting (0 Clear … 1 Tinted) to a tint: Clear keeps a light veil over the
-- blur, Tinted is close to solid, as macOS's own notifications are.
colors.CLEAR_TINT, colors.TINTED_TINT = 0.2, 0.85
function colors.fromGlass(amount: number): number
    local a = math.clamp(amount, 0, 1)
    return math.floor((colors.CLEAR_TINT + a * (colors.TINTED_TINT - colors.CLEAR_TINT)) * 1000 + 0.5) / 1000
end

local function number(s: string?): number?
    local n = tonumber(s)
    if n == nil or n ~= n then return nil end
    return n
end

-- The tint: shell var signpost.tint (setup's `tint`) when set, else, in the glass style, macOS's
-- glass setting as setup read it (signpost.glassTint), else nil (the style's default). The solid
-- style keeps its own opacities unless a tint is set by hand.
function colors.tint(vars: { [string]: string }?, style: string?): number?
    local own = number(vars and vars["signpost.tint"])
    if own then return math.clamp(own, 0, 1) end
    if style == "solid" then return nil end
    local glass = number(vars and vars["signpost.glassTint"])
    if glass then return colors.fromGlass(glass) end
    return nil
end

-- Built sets are kept, so the same inputs give the same table (the sheet cache compares it).
local cache: { [string]: Colors } = {}

-- The shell var signpost.theme = "dark" (set by setup) keeps the always-dark colors;
-- signpost.tint sets the tint. `style` is the style the widget keeps (nil: glass);
-- `appearance` is macOS's ("light" or "dark", ctx.data.appearance).
function colors.pick(vars: { [string]: string }?, style: string?, appearance: string?): Colors
    local theme = if vars and vars["signpost.theme"] == "dark" then "dark" else nil
    local name = if colors.isStyle(style) then style :: string else "glass"
    local tint = colors.tint(vars, name)
    local night = if appearance == "dark" then "dark" else nil
    if name == "glass" and tint == nil then
        return if theme then colors.dark elseif night then colors.themedDark else colors.themed
    end
    local key = (theme or "themed") .. ":" .. name .. ":" .. tostring(tint) .. ":" .. (night or "light")
    local found = cache[key]
    if not found then
        found = colors.make(theme, tint, name, night)
        cache[key] = found
    end
    return found
end

return colors
