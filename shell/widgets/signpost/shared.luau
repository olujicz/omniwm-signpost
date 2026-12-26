--!strict
-- Small helpers the widget's layers share. Pure: no ui/omniwm globals, so tests run outside OmniShell.

local shared = {}

-- The accents the sheet uses: the dark-mode hex value, and the system color colors.luau uses so
-- the accent adapts to light mode.
shared.ACCENTS = {
    blue = { hex = "#0a84ff", role = "blue" },
    amber = { hex = "#ffb340", role = "orange" },
} :: { [string]: { hex: string, role: string } }

-- Whether the island instance on `display` is the one a command for `wanted` is for: the display
-- it names (a display id, bar.monitorId, such as "display:2", which is unique, or a name, which
-- can repeat), else the display whose active workspace is the focused one (island.focused is
-- keyboard focus, not this). `focusedWorkspace` is the focused workspace's id (its raw name, from
-- ctx.data.workspaces). The display's workspaces come from its bar; `navWorkspace` (the
-- island's navigation.workspace, the display's active workspace) covers a display with no bar.
function shared.isTarget(wanted: string?, display: string, workspaces: { any }?, focusedWorkspace: string?,
    monitorId: string?, navWorkspace: string?): boolean
    if wanted then return wanted == monitorId or wanted == display end
    if not focusedWorkspace then return false end
    if navWorkspace ~= nil and navWorkspace == focusedWorkspace then return true end
    for _, w in workspaces or {} do
        if w.id == focusedWorkspace then return true end
    end
    return false
end

-- Whether this display shows the focused workspace, from its navigation snapshot: true when
-- either is unknown, so the caller shows rather than stays quiet for good.
function shared.showsFocused(navWorkspace: string?, focusedWorkspace: string?): boolean
    return navWorkspace == nil or focusedWorkspace == nil or navWorkspace == focusedWorkspace
end

-- `sheet` trigger values: "<toggle|open|close>" or "<action> <display id>" (init.luau sends the
-- focused display, which works on displays without a workspace bar).
function shared.sheetCommand(value: string?): (string, string?)
    local action, display = string.match(value or "", "^([a-z]+)[ ]+([^ ]+)$")
    if action then return action, display end
    local only = string.match(value or "", "^([a-z]+)$")
    return only or "toggle", nil
end

-- A rough width for `text` in the system font when the shell can't measure it: an average
-- character is a little over half the size wide, a bit more when bold. Errs wide, so text
-- isn't cut short.
function shared.estimateWidth(text: string, size: number, weight: string?): number
    local n = utf8.len(text) or #text
    local per = if weight == "semibold" or weight == "bold" then 0.62 else 0.58
    return math.ceil(n * size * per)
end

-- `size` in whole pixels, one more if centering it in `area` would put its edges between two pixels, which
-- blurs every line on it. `pixel`: one pixel in points (colors' `hairline`).
function shared.snapped(size: number, area: number, pixel: number): number
    local pixels = math.ceil(size / pixel - 0.001)
    local free = math.floor(area / pixel + 0.5) - pixels
    return (if free % 2 == 0 then pixels else pixels + 1) * pixel
end

return shared
