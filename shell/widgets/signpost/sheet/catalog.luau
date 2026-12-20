--!strict
-- Friendly names and groups for OmniWM action ids (port of TileCue's ActionCatalog.swift).

local catalog = {}

-- Anything missing falls back to `humanize`; names it already gives ("balanceSizes") are left out.
catalog.names = {
    -- Bound by Signpost (config/signpost/setup.luau), not OmniWM hotkeys.
    ["signpost.windowState"] = "Window state & why",
    ["signpost.bring"] = "Bring the window that opened elsewhere",
    -- Mouse shortcuts from settings.luau's gestures (config/signpost/cheatsheet.luau).
    ["signpost.mouseMove"] = "Move tiled window", ["signpost.mouseResize"] = "Resize tiled window",
    ["signpost.mouseScroll"] = "Scroll columns",
    ["focus"] = "Focus window", ["move"] = "Move window",
    ["focusPrevious"] = "Previously focused window",
    ["focusColumnFirst"] = "First column", ["focusColumnLast"] = "Last column",
    ["focusWindowInColumn"] = "Tab / window in column",
    ["consumeWindowIntoColumn"] = "Pull window into column", ["expelWindowFromColumn"] = "Push window out of column",
    -- OmniWM after 0.9 replaced centerColumn with alignColumn.left, .center and .right.
    ["alignColumn.center"] = "Center column",
    -- Added after OmniWM 0.9.5: switch the saved Center Focused Column setting.
    ["setCenterFocusedColumn.never"] = "Centering: never", ["setCenterFocusedColumn.always"] = "Centering: always",
    ["setCenterFocusedColumn.onOverflow"] = "Centering: on overflow",
    ["switchWorkspace"] = "Go to workspace", ["moveToWorkspace"] = "Send window to workspace",
    ["workspaceBackAndForth"] = "Last workspace on this screen",
    ["focusMonitorPrevious"] = "Previous monitor", ["focusMonitorNext"] = "Next monitor",
    ["focusMonitorLast"] = "Last workspace (back & forth)",
    ["moveWindowToMonitor"] = "Send window to monitor",
    ["moveColumnToWorkspaceUp"] = "Send column to workspace above",
    ["moveColumnToWorkspaceDown"] = "Send column to workspace below",
    ["toggleFullscreen"] = "Fullscreen", ["toggleNativeFullscreen"] = "Native fullscreen",
    ["toggleContainerFullPrimarySpan"] = "Maximize column", ["expandContainerToAvailablePrimarySpan"] = "Fill free space",
    ["cycleSizeForward"] = "Cycle column width", ["cycleSizeBackward"] = "Cycle column width back",
    ["setContainerPrimarySpan"] = "Column width", ["setWindowSecondarySpan"] = "Window height",
    ["toggleColumnTabbed"] = "Tabbed column",
    ["toggleFocusedWindowFloating"] = "Float / tile window", ["toggleFloatingFocus"] = "Focus floating ⇄ tiled",
    ["raiseAllFloatingWindows"] = "Raise floating windows", ["closeFocusedWindow"] = "Close window",
    ["toggleScratchpad"] = "Show scratchpad", ["assignFocusedWindowToScratchpad"] = "Put window in scratchpad",
    ["openCommandPalette"] = "Command palette", ["toggleOverview"] = "Overview", ["openMenuAnywhere"] = "App menu anywhere",
    ["toggleHiddenBarPanel"] = "Hidden menu-bar icons", ["toggleQuakeTerminal"] = "Quake terminal",
    ["toggleWorkspaceLayout"] = "Switch layout niri ⇄ dwindle",
    ["switchWorkspace.previous"] = "Previous workspace", ["switchWorkspace.next"] = "Next workspace",
    ["setContainerPrimarySpan.decrease10Percent"] = "Column narrower",
    ["setContainerPrimarySpan.increase10Percent"] = "Column wider",
    ["setWindowSecondarySpan.decrease10Percent"] = "Window shorter",
    ["setWindowSecondarySpan.increase10Percent"] = "Window taller",
    -- OmniWM 0.8 renamed the resize actions.
    ["resizeContainerPrimarySpan.shrink"] = "Column narrower", ["resizeContainerPrimarySpan.grow"] = "Column wider",
    ["resizeWindowPrimarySpan.shrink"] = "Window narrower", ["resizeWindowPrimarySpan.grow"] = "Window wider",
    ["resizeWindowSecondarySpan.shrink"] = "Window shorter", ["resizeWindowSecondarySpan.grow"] = "Window taller",
    ["openCommandPalette.windows"] = "Palette: windows", ["openCommandPalette.menu"] = "Palette: app menu",
    ["openCommandPalette.clipboard"] = "Palette: clipboard", ["openCommandPalette.commands"] = "Palette: commands",
    ["openCommandPalette.applications"] = "Palette: launcher", ["openCommandPalette.files"] = "Palette: files",
    ["volumeMute"] = "Mute",
    ["mediaPlayPause"] = "Play / pause", ["mediaNext"] = "Next track", ["mediaPrevious"] = "Previous track",
    ["toggleShortcutPause"] = "Pause shortcuts", ["beginPrefix"] = "Prefix mode (next key only)",
    ["toggleWindowMode"] = "Enter / leave window mode",
    ["setWindowMark"] = "Mark window",
    -- Added in the OmniWM 0.8 canaries.
    ["focusDownOrLeft"] = "Focus back through workspace", ["focusUpOrRight"] = "Focus forward through workspace",
    ["focusWindowTop"] = "Top window in column", ["focusWindowBottom"] = "Bottom window in column",
    ["focusWindowDownOrTop"] = "Next window in column (wraps)",
    ["focusWindowUpOrBottom"] = "Previous window in column (wraps)",
    ["focusWindowOrWorkspaceDown"] = "Focus down or next workspace",
    ["focusWindowOrWorkspaceUp"] = "Focus up or previous workspace",
    ["switchWorkspaceSlot"] = "Go to workspace slot", ["moveToWorkspaceSlot"] = "Send window to workspace slot",
    ["moveWindowToWorkspaceUp"] = "Send window to workspace above",
    ["moveWindowToWorkspaceDown"] = "Send window to workspace below",
    ["moveColumnToWorkspace"] = "Send column to workspace", ["moveWorkspaceToMonitor"] = "Send workspace to monitor",
    ["moveColumnToIndex"] = "Move column to position",
    ["moveWindowDown"] = "Move window down in column", ["moveWindowUp"] = "Move window up in column",
    ["moveWindowDownOrToWorkspaceDown"] = "Move window down or to next workspace",
    ["moveWindowUpOrToWorkspaceUp"] = "Move window up or to previous workspace",
    ["cycleWindowPrimarySpanForward"] = "Cycle window width",
    ["cycleWindowPrimarySpanBackward"] = "Cycle window width back",
    ["cycleWindowSecondarySpanForward"] = "Cycle window height",
    ["cycleWindowSecondarySpanBackward"] = "Cycle window height back",
    ["resetWindowSecondarySpan"] = "Reset window height",
    ["moveToRoot"] = "Move to root (dwindle)", ["toggleSplit"] = "Toggle split (dwindle)",
    ["swapSplit"] = "Swap split (dwindle)", ["preselect"] = "Preselect split (dwindle)",
    ["preselectClear"] = "Clear preselection (dwindle)",
    ["resizeGrow.horizontal"] = "Grow width", ["resizeGrow.vertical"] = "Grow height",
    ["resizeShrink.horizontal"] = "Shrink width", ["resizeShrink.vertical"] = "Shrink height",
    ["resizeFocusedWindow.grow"] = "Grow window", ["resizeFocusedWindow.shrink"] = "Shrink window",
    ["rescueOffscreenWindows"] = "Rescue off-screen windows",
    ["toggleWorkspaceBarVisibility"] = "Show / hide workspace bar", ["toggleSystemStats"] = "System stats",
    ["openShellApp"] = "Open shell app", ["newShellAppWindow"] = "New shell app window",
    -- Added in OmniWM 0.9.
    ["undo"] = "Undo layout change", ["redo"] = "Redo layout change", ["openSettings"] = "OmniWM settings", ["openCommunity"] = "OmniWM Community",
    ["setVisibleContainers"] = "Columns on screen",
    ["resizeInDirection.left"] = "Resize toward left", ["resizeInDirection.right"] = "Resize toward right",
    ["resizeInDirection.up"] = "Resize toward up", ["resizeInDirection.down"] = "Resize toward down",
    -- Not OmniWM hotkeys: synthesized from [windowSwitcher] by OmniWMSettings.
    ["windowSwitcher.activeWorkspace"] = "Window switcher: this workspace",
    ["windowSwitcher.allWorkspaces"] = "Window switcher: all workspaces",
    ["windowSwitcher.remembered"] = "Window switcher: last scope",
    ["windowSwitcher.visibleWorkspaces"] = "Window switcher: visible workspaces",
} :: { [string]: string }

-- The sheet's own row, which is not an OmniWM action.
catalog.cheatSheetID = "signpost.cheatSheet"
-- The Window mode card's Esc row, which OmniWM hard-wires.
catalog.modeEscapeID = "signpost.modeEscape"

-- Bases whose dotted actions share one line: "Palette ✦ +" then W windows, X commands, …
catalog.families = { openCommandPalette = "Palette", windowSwitcher = "Window switcher" } :: { [string]: string }

-- Opposite actions that share one line when only their key differs.
catalog.pairs = {
    { next = "switchWorkspace.next", previous = "switchWorkspace.previous", name = "Next / previous workspace" },
    { next = "focusMonitorNext", previous = "focusMonitorPrevious", name = "Next / previous monitor" },
}

-- Bases listed first within their group, most used first; others follow in OmniWM's order.
catalog.priority = {
    "openCommandPalette", "windowSwitcher", "toggleOverview", "openMenuAnywhere",
    "toggleHiddenBarPanel", "toggleQuakeTerminal", "toggleWorkspaceLayout",
}

catalog.Group = {
    navigate = "Navigate",
    workspaces = "Workspaces & monitors",
    columns = "Columns & sizing",
    windows = "Windows",
    tools = "Tools",
    -- The mode actions plus the single keys that work inside Window / Prefix mode.
    windowMode = "Window mode",
    -- Window mode's keys that size and arrange windows: a card of their own, so neither is too
    -- long for the sheet.
    windowModeSizing = "Window mode: sizing",
}

catalog.groupOrder = { "Navigate", "Workspaces & monitors", "Columns & sizing", "Windows", "Tools", "Window mode", "Window mode: sizing" }

-- Series OmniWM numbers from 0 (`switchWorkspace.0` is workspace 1). Others start at 1.
catalog.zeroBasedSeries = { switchWorkspace = true, moveToWorkspace = true, moveColumnToWorkspace = true, focusColumn = true } :: { [string]: boolean }

-- Actions that enter or leave a keyboard mode; they head the Window mode card.
local modeActions = { toggleWindowMode = true, beginPrefix = true, exitKeyboardMode = true }

local navigation = {} :: { [string]: boolean }
for _, id in {
    "focus", "move", "focusPrevious", "focusColumnFirst", "focusColumnLast", "focusColumn", "focusWindowInColumn",
    "moveColumnToFirst", "moveColumnToLast", "consumeWindowIntoColumn", "expelWindowFromColumn", "moveColumn",
    "focusDownOrLeft", "focusUpOrRight", "focusWindowTop", "focusWindowBottom", "focusWindowDownOrTop",
    "focusWindowUpOrBottom", "moveWindowDown", "moveWindowUp", "moveColumnToIndex",
} do
    navigation[id] = true
end

local function has(s: string, part: string): boolean
    return string.find(s, part, 1, true) ~= nil
end

-- An action id's base and member: "switchWorkspace.2" -> "switchWorkspace" and "2" (nil when none).
function catalog.base(id: string): string
    return string.match(id, "^[^.]*") :: string
end
function catalog.member(id: string): string?
    return string.match(id, "^[^.]*%.(.*)$")
end

-- A family member's action without its family's name before it: "Palette: windows" -> "windows".
function catalog.memberAction(actionID: string, action: string): string
    local family = catalog.families[catalog.base(actionID)]
    if not family then return action end
    local prefix = family .. ": "
    return if string.sub(action, 1, #prefix) == prefix then string.sub(action, #prefix + 1) else action
end

-- Ids whose card isn't their base's (Signpost's own ids share the base "signpost").
local BY_ID: { [string]: string } = {
    ["signpost.mouseMove"] = catalog.Group.windows, ["signpost.mouseResize"] = catalog.Group.windows,
    ["signpost.mouseScroll"] = catalog.Group.navigate,
}

-- The card for an action id: its own, else its base's.
function catalog.groupOf(id: string): string
    return BY_ID[id] or catalog.group(catalog.base(id))
end

function catalog.group(base: string): string
    if navigation[base] then return catalog.Group.navigate end
    if modeActions[base] then return catalog.Group.windowMode end
    if string.sub(base, -10) == "WindowMark" then return catalog.Group.windows end
    if base == "toggleWorkspaceLayout" then return catalog.Group.tools end
    if has((string.gsub(base, "[A-Z]", string.lower)), "workspace") or has(base, "Monitor") then return catalog.Group.workspaces end
    if has(base, "Span") or has(base, "Size") or has(base, "Fullscreen") or has(base, "resize")
        or base == "setVisibleContainers" or base == "centerColumn" or base == "alignColumn" or base == "setCenterFocusedColumn" or base == "centerVisibleColumns" or base == "toggleColumnTabbed" then
        return catalog.Group.columns
    end
    if has(base, "Float") or has(base, "Scratchpad") or base == "closeFocusedWindow" or base == "undo"
        or base == "redo" then
        return catalog.Group.windows
    end
    return catalog.Group.tools
end

-- "switchWorkspace.next" -> "Switch workspace next"
function catalog.humanize(id: string): string
    local out = string.gsub(string.gsub(id, "%.", " "), "[A-Z]", function(c: string): string
        return " " .. string.lower(c) -- locale-safe: c is one byte matched by [A-Z]
    end)
    return (string.gsub(out, "^[a-z]", string.upper))
end

-- Actions that work in only one layout, from `omniwmctl query commands` (SURFACE niri or
-- dwindle) matched to their hotkey ids in OmniWM's ActionCatalog. Everything else is shared.
local LAYOUT_ONLY: { [string]: string } = {}
for _, id in {
    "alignColumn", "centerColumn", "centerVisibleColumns", "consumeOrExpelWindowLeft", "consumeOrExpelWindowRight",
    "consumeWindowIntoColumn", "cycleWindowPrimarySpanBackward", "cycleWindowPrimarySpanForward",
    "cycleWindowSecondarySpanBackward", "cycleWindowSecondarySpanForward", "expandContainerToAvailablePrimarySpan",
    "expelWindowFromColumn", "focusColumn", "focusColumnFirst", "focusColumnLast", "focusDownOrLeft",
    "focusUpOrRight", "focusWindowBottom", "focusWindowInColumn", "focusWindowOrWorkspaceDown",
    "focusWindowOrWorkspaceUp", "focusWindowTop", "moveColumnToFirst", "moveColumnToIndex", "moveColumnToLast",
    "moveColumnToWorkspace", "moveColumnToWorkspaceDown", "moveColumnToWorkspaceUp",
    "moveWindowDownOrToWorkspaceDown", "moveWindowUpOrToWorkspaceUp", "resetWindowSecondarySpan",
    "resizeContainerPrimarySpan", "resizeWindowPrimarySpan", "resizeWindowSecondarySpan", "toggleColumnTabbed",
    "toggleContainerFullPrimarySpan",
} do
    LAYOUT_ONLY[id] = "niri"
end
for _, id in { "moveToRoot", "preselect", "preselectClear", "resizeFocusedWindow", "resizeGrow",
    "resizeInDirection", "resizeShrink", "swapSplit", "toggleSplit" } do
    LAYOUT_ONLY[id] = "dwindle"
end
-- The wheel scrolls Niri columns only.
LAYOUT_ONLY["signpost.mouseScroll"] = "niri"

-- "niri" or "dwindle" for an action that only works there ("focusColumn.3" goes by its base).
function catalog.layoutOf(actionID: string): string?
    return LAYOUT_ONLY[actionID] or LAYOUT_ONLY[catalog.base(actionID)]
end

return catalog
