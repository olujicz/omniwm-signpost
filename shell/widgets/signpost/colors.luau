--!strict
-- Signpost's colors. `themed` uses the shell palette's roles, so notices, the sheet, the column
-- map and the meeting chip follow the theme and macOS light/dark like OmniWM's own widgets.
-- `dark` is the original always-dark look (setup{ followAppearance = false }).
-- Notice accents and the call dot stay fixed: they carry meaning. Pure; tested by
-- tests/colors.test.luau.

local colors = {}

export type Colors = {
    text: string, muted: string, hyper: string, onAccent: string,
    -- notices
    pill: string, glass: string, banner: string, bannerBorder: string, chip: string, hud: string,
    shadow: string, shadowStrong: string,
    -- sheet
    sheet: string, sheetBorder: string, sheetShadow: string, cap: string, card: string, cardBorder: string,
    hover: string, field: string, fieldBorder: string, esc: string, tag: string,
    -- column map, meeting chip, component panel
    segment: string, segmentDim: string, segmentTabs: string, overlay: string, panel: string,
}

colors.dark = {
    text = "#f2f2f4", muted = "#a7a9b2", hyper = "#ffb340", onAccent = "#ffffff",
    pill = "#121317d9", glass = "#ffffff10", banner = "#16171bf0", bannerBorder = "#ffffff14", chip = "#000000b3",
    hud = "#121317e6", shadow = "#00000066", shadowStrong = "#00000080",
    sheet = "#101114eb", sheetBorder = "#ffffff12", sheetShadow = "#00000099", cap = "#ffffff1f", card = "#ffffff08",
    cardBorder = "#ffffff0f", hover = "#ffffff14", field = "#ffffff10", fieldBorder = "#ffffff1f", esc = "#ffffff14",
    tag = "#ffffff0d",
    segment = "#f2f2f4", segmentDim = "#ffffff4d", segmentTabs = "#ffffff8c", overlay = "#000000b3", panel = "#121317f2",
} :: Colors

colors.themed = {
    text = "foreground", muted = "secondaryForeground", hyper = "accent", onAccent = "#ffffff",
    pill = "surface/0.88", glass = "foreground/0.06", banner = "surface/0.95", bannerBorder = "foreground/0.08",
    chip = "surface/0.85", hud = "surface/0.92", shadow = "shadow/0.35", shadowStrong = "shadow/0.45",
    sheet = "surface/0.94", sheetBorder = "foreground/0.08", sheetShadow = "shadow/0.5", cap = "foreground/0.12",
    card = "foreground/0.03", cardBorder = "foreground/0.06", hover = "foreground/0.08", field = "foreground/0.06",
    fieldBorder = "foreground/0.12", esc = "foreground/0.08", tag = "foreground/0.05",
    segment = "foreground", segmentDim = "foreground/0.3", segmentTabs = "foreground/0.55", overlay = "surface/0.85",
    panel = "surface/0.95",
} :: Colors

-- The shell var signpost.theme = "dark" (set by setup) keeps the original look.
function colors.pick(vars: { [string]: string }?): Colors
    if vars and vars["signpost.theme"] == "dark" then return colors.dark end
    return colors.themed
end

-- Hex colors take an alpha byte; palette roles take a decimal opacity.
function colors.alpha(color: string, alpha: string): string
    if string.sub(color, 1, 1) == "#" then return string.sub(color, 1, 7) .. alpha end
    return color .. "/" .. tostring((tonumber(alpha, 16) or 255) / 255)
end

return colors
