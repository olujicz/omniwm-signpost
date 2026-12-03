--!strict
-- Friendly names and groups for OmniWM action ids (port of TileCue's ActionCatalog.swift).

local catalog = {}

-- Anything missing falls back to `humanize`.
catalog.names = {
    -- Bound by Signpost (config/signpost/setup.luau), not OmniWM hotkeys.
    ["signpost.windowState"] = "Window state & why",
    ["signpost.bring"] = "Bring the window that opened elsewhere",
    ["signpost.meeting"] = "Meeting mode on / off",
    ["focus"] = "Focus window", ["move"] = "Move window",
    ["focusPrevious"] = "Previously focused window",
    ["focusColumnFirst"] = "First column", ["focusColumnLast"] = "Last column",
    ["focusColumn"] = "Focus column", ["focusWindowInColumn"] = "Tab / window in column",
    ["moveColumnToFirst"] = "Move column to first", ["moveColumnToLast"] = "Move column to last",
    ["consumeWindowIntoColumn"] = "Pull window into column", ["expelWindowFromColumn"] = "Push window out of column",
    ["centerColumn"] = "Center column",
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
    ["balanceSizes"] = "Balance sizes", ["toggleColumnTabbed"] = "Tabbed column",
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
    ["volumeUp"] = "Volume up", ["volumeDown"] = "Volume down", ["volumeMute"] = "Mute",
    ["mediaPlayPause"] = "Play / pause", ["mediaNext"] = "Next track", ["mediaPrevious"] = "Previous track",
    ["toggleShortcutPause"] = "Pause shortcuts", ["beginPrefix"] = "Prefix mode (next key only)",
    ["toggleWindowMode"] = "Enter / leave window mode", ["exitKeyboardMode"] = "Exit keyboard mode",
    ["setWindowMark"] = "Mark window", ["removeWindowMark"] = "Remove window mark",
    -- Added in the OmniWM 0.8 canaries.
    ["focusDownOrLeft"] = "Focus back through workspace", ["focusUpOrRight"] = "Focus forward through workspace",
    ["focusWindowTop"] = "Top window in column", ["focusWindowBottom"] = "Bottom window in column",
    ["focusWindowDownOrTop"] = "Next window in column (wraps)",
    ["focusWindowUpOrBottom"] = "Previous window in column (wraps)",
    ["focusWindowOrWorkspaceDown"] = "Focus down or next workspace",
    ["focusWindowOrWorkspaceUp"] = "Focus up or previous workspace",
    ["centerVisibleColumns"] = "Center visible columns",
    ["switchWorkspaceSlot"] = "Go to workspace slot", ["moveToWorkspaceSlot"] = "Send window to workspace slot",
    ["moveWindowToWorkspaceUp"] = "Send window to workspace above",
    ["moveWindowToWorkspaceDown"] = "Send window to workspace below",
    ["moveColumnToWorkspace"] = "Send column to workspace", ["moveWorkspaceToMonitor"] = "Send workspace to monitor",
    ["moveColumn"] = "Move column", ["moveColumnToIndex"] = "Move column to position",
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
}

catalog.groupOrder = { "Navigate", "Workspaces & monitors", "Columns & sizing", "Windows", "Tools", "Window mode" }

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

function catalog.group(base: string): string
    if navigation[base] then -- Actions that work in only one layout, from `omniwmctl query commands` (SURFACE niri or
-- dwindle) matched to their hotkey ids in OmniWM's ActionCatalog. Everything else is shared.
local LAYOUT_ONLY: { [string]: string } = {}
for _, id in {
    "centerColumn", "centerVisibleColumns", "consumeOrExpelWindowLeft", "consumeOrExpelWindowRight",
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

-- "niri" or "dwindle" for an action that only works there ("focusColumn.3" goes by its base).
function catalog.layoutOf(actionID: string): string?
    local base = string.match(actionID, "^[^.]*") or actionID
    return LAYOUT_ONLY[base]
end

return catalog.Group.navigate end
    if modeActions[base] then -- Actions that work in only one layout, from `omniwmctl query commands` (SURFACE niri or
-- dwindle) matched to their hotkey ids in OmniWM's ActionCatalog. Everything else is shared.
local LAYOUT_ONLY: { [string]: string } = {}
for _, id in {
    "centerColumn", "centerVisibleColumns", "consumeOrExpelWindowLeft", "consumeOrExpelWindowRight",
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

-- "niri" or "dwindle" for an action that only works there ("focusColumn.3" goes by its base).
function catalog.layoutOf(actionID: string): string?
    local base = string.match(actionID, "^[^.]*") or actionID
    return LAYOUT_ONLY[base]
end

return catalog.Group.windowMode end
    if string.sub(base, -10) == "WindowMark" then -- Actions that work in only one layout, from `omniwmctl query commands` (SURFACE niri or
-- dwindle) matched to their hotkey ids in OmniWM's ActionCatalog. Everything else is shared.
local LAYOUT_ONLY: { [string]: string } = {}
for _, id in {
    "centerColumn", "centerVisibleColumns", "consumeOrExpelWindowLeft", "consumeOrExpelWindowRight",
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

-- "niri" or "dwindle" for an action that only works there ("focusColumn.3" goes by its base).
function catalog.layoutOf(actionID: string): string?
    local base = string.match(actionID, "^[^.]*") or actionID
    return LAYOUT_ONLY[base]
end

return catalog.Group.windows end
    if base == "toggleWorkspaceLayout" then -- Actions that work in only one layout, from `omniwmctl query commands` (SURFACE niri or
-- dwindle) matched to their hotkey ids in OmniWM's ActionCatalog. Everything else is shared.
local LAYOUT_ONLY: { [string]: string } = {}
for _, id in {
    "centerColumn", "centerVisibleColumns", "consumeOrExpelWindowLeft", "consumeOrExpelWindowRight",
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

-- "niri" or "dwindle" for an action that only works there ("focusColumn.3" goes by its base).
function catalog.layoutOf(actionID: string): string?
    local base = string.match(actionID, "^[^.]*") or actionID
    return LAYOUT_ONLY[base]
end

return catalog.Group.tools end
    if has(string.lower(base), "workspace") or has(base, "Monitor") then -- Actions that work in only one layout, from `omniwmctl query commands` (SURFACE niri or
-- dwindle) matched to their hotkey ids in OmniWM's ActionCatalog. Everything else is shared.
local LAYOUT_ONLY: { [string]: string } = {}
for _, id in {
    "centerColumn", "centerVisibleColumns", "consumeOrExpelWindowLeft", "consumeOrExpelWindowRight",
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

-- "niri" or "dwindle" for an action that only works there ("focusColumn.3" goes by its base).
function catalog.layoutOf(actionID: string): string?
    local base = string.match(actionID, "^[^.]*") or actionID
    return LAYOUT_ONLY[base]
end

return catalog.Group.workspaces end
    if has(base, "Span") or has(base, "Size") or has(base, "Fullscreen")
        or base == "centerColumn" or base == "centerVisibleColumns" or base == "toggleColumnTabbed" then
        -- Actions that work in only one layout, from `omniwmctl query commands` (SURFACE niri or
-- dwindle) matched to their hotkey ids in OmniWM's ActionCatalog. Everything else is shared.
local LAYOUT_ONLY: { [string]: string } = {}
for _, id in {
    "centerColumn", "centerVisibleColumns", "consumeOrExpelWindowLeft", "consumeOrExpelWindowRight",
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

-- "niri" or "dwindle" for an action that only works there ("focusColumn.3" goes by its base).
function catalog.layoutOf(actionID: string): string?
    local base = string.match(actionID, "^[^.]*") or actionID
    return LAYOUT_ONLY[base]
end

return catalog.Group.columns
    end
    if has(base, "Float") or has(base, "Scratchpad") or base == "closeFocusedWindow" then
        -- Actions that work in only one layout, from `omniwmctl query commands` (SURFACE niri or
-- dwindle) matched to their hotkey ids in OmniWM's ActionCatalog. Everything else is shared.
local LAYOUT_ONLY: { [string]: string } = {}
for _, id in {
    "centerColumn", "centerVisibleColumns", "consumeOrExpelWindowLeft", "consumeOrExpelWindowRight",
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

-- "niri" or "dwindle" for an action that only works there ("focusColumn.3" goes by its base).
function catalog.layoutOf(actionID: string): string?
    local base = string.match(actionID, "^[^.]*") or actionID
    return LAYOUT_ONLY[base]
end

return catalog.Group.windows
    end
    -- Actions that work in only one layout, from `omniwmctl query commands` (SURFACE niri or
-- dwindle) matched to their hotkey ids in OmniWM's ActionCatalog. Everything else is shared.
local LAYOUT_ONLY: { [string]: string } = {}
for _, id in {
    "centerColumn", "centerVisibleColumns", "consumeOrExpelWindowLeft", "consumeOrExpelWindowRight",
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

-- "niri" or "dwindle" for an action that only works there ("focusColumn.3" goes by its base).
function catalog.layoutOf(actionID: string): string?
    local base = string.match(actionID, "^[^.]*") or actionID
    return LAYOUT_ONLY[base]
end

return catalog.Group.tools
end

-- "switchWorkspace.next" -> "Switch workspace next"
function catalog.humanize(id: string): string
    local out = string.gsub(string.gsub(id, "%.", " "), "[A-Z]", function(c: string): string
        return " " .. string.lower(c)
    end)
    return string.upper(string.sub(out, 1, 1)) .. string.sub(out, 2)
end

-- Actions that work in only one layout, from `omniwmctl query commands` (SURFACE niri or
-- dwindle) matched to their hotkey ids in OmniWM's ActionCatalog. Everything else is shared.
local LAYOUT_ONLY: { [string]: string } = {}
for _, id in {
    "centerColumn", "centerVisibleColumns", "consumeOrExpelWindowLeft", "consumeOrExpelWindowRight",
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

-- "niri" or "dwindle" for an action that only works there ("focusColumn.3" goes by its base).
function catalog.layoutOf(actionID: string): string?
    local base = string.match(actionID, "^[^.]*") or actionID
    return LAYOUT_ONLY[base]
end

return catalog
