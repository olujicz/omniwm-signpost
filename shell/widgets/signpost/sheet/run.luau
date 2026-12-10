--!strict
-- What a cheat-sheet row runs when you click it (or press Return on it): the action id from
-- settings.luau as an `omniwm.run` command ("switch-workspace 3"). Pure; tested by
-- tests/sheet-run.test.luau.
--
-- Ids follow OmniWM's ActionCatalog; commands follow `omniwmctl query commands`. Workspace and
-- column numbers in ids are zero-based (switchWorkspace.2 is workspace "3"), the CLI's are one-based.
-- An id with no matching command (undo, marks, opening apps, Signpost's own keys) gives nil, and
-- its row isn't clickable. A series row ("Go to workspace 1–9") runs only by Return, when the
-- query names one of its keys.

local search = require("./search")
local catalog = require("./catalog")

local run = {}

-- Ids whose command is fixed.
local FIXED: { [string]: string } = {
    balanceSizes = "balance-sizes",
    beginPrefix = "begin-prefix",
    -- OmniWM 0.9's id and command. Later builds read it as alignColumn.center and save that id.
    centerColumn = "center-column",
    centerVisibleColumns = "center-visible-columns",
    closeFocusedWindow = "close-focused-window",
    consumeOrExpelWindowLeft = "consume-or-expel-window-left",
    consumeOrExpelWindowRight = "consume-or-expel-window-right",
    consumeWindowIntoColumn = "consume-window-into-column",
    cycleSizeBackward = "cycle-size backward",
    cycleSizeForward = "cycle-size forward",
    cycleWindowPrimarySpanBackward = "cycle-window-primary-span backward",
    cycleWindowPrimarySpanForward = "cycle-window-primary-span forward",
    cycleWindowSecondarySpanBackward = "cycle-window-secondary-span backward",
    cycleWindowSecondarySpanForward = "cycle-window-secondary-span forward",
    exitKeyboardMode = "exit-keyboard-mode",
    expandContainerToAvailablePrimarySpan = "expand-container-to-available-primary-span",
    expelWindowFromColumn = "expel-window-from-column",
    focusColumnFirst = "focus-column first",
    focusColumnLast = "focus-column last",
    focusDownOrLeft = "focus down-or-left",
    focusMonitorLast = "focus-monitor last",
    focusMonitorNext = "focus-monitor next",
    focusMonitorPrevious = "focus-monitor prev",
    focusPrevious = "focus previous",
    focusUpOrRight = "focus up-or-right",
    focusWindowBottom = "focus-window bottom",
    focusWindowDownOrTop = "focus-window down-or-top",
    focusWindowOrWorkspaceDown = "focus-window-or-workspace-down",
    focusWindowOrWorkspaceUp = "focus-window-or-workspace-up",
    focusWindowTop = "focus-window top",
    focusWindowUpOrBottom = "focus-window up-or-bottom",
    mediaNext = "media-next",
    mediaPlayPause = "media-play-pause",
    mediaPrevious = "media-previous",
    moveColumnToFirst = "move-column-to-first",
    moveColumnToLast = "move-column-to-last",
    moveColumnToWorkspaceDown = "move-column-to-workspace down",
    moveColumnToWorkspaceUp = "move-column-to-workspace up",
    moveToRoot = "move-to-root",
    moveWindowDown = "move-window-down",
    moveWindowDownOrToWorkspaceDown = "move-window-down-or-to-workspace-down",
    moveWindowToWorkspaceDown = "move-to-workspace down",
    moveWindowToWorkspaceUp = "move-to-workspace up",
    moveWindowUp = "move-window-up",
    moveWindowUpOrToWorkspaceUp = "move-window-up-or-to-workspace-up",
    openCommandPalette = "open-command-palette",
    openMenuAnywhere = "open-menu-anywhere",
    openSettings = "open-settings",
    preselectClear = "preselect clear",
    raiseAllFloatingWindows = "raise-all-floating-windows",
    rescueOffscreenWindows = "rescue-offscreen-windows",
    resetWindowSecondarySpan = "reset-window-secondary-span",
    swapSplit = "swap-split",
    toggleColumnTabbed = "toggle-column-tabbed",
    toggleContainerFullPrimarySpan = "toggle-container-full-primary-span",
    toggleFloatingFocus = "toggle-floating-focus",
    toggleFocusedWindowFloating = "toggle-focused-window-floating",
    toggleFullscreen = "toggle-fullscreen",
    toggleHiddenBarPanel = "hidden-bar panel",
    toggleNativeFullscreen = "toggle-native-fullscreen",
    toggleOverview = "toggle-overview",
    toggleQuakeTerminal = "toggle-quake-terminal",
    toggleShortcutPause = "toggle-shortcut-pause",
    toggleSplit = "toggle-split",
    toggleSystemStats = "toggle-system-stats",
    toggleWindowMode = "toggle-window-mode",
    toggleWorkspaceBarVisibility = "toggle-workspace-bar",
    toggleWorkspaceLayout = "toggle-workspace-layout",
    volumeDown = "volume-down",
    volumeMute = "volume-mute",
    volumeUp = "volume-up",
    workspaceBackAndForth = "switch-workspace back-and-forth",
    ["switchWorkspace.next"] = "switch-workspace next",
    ["switchWorkspace.previous"] = "switch-workspace prev",
    ["signpost.modeEscape"] = "exit-keyboard-mode",
}

-- `base.<n>` -> command .. " " .. (n + offset). Offset 1 where the id counts from zero.
local NUMBERED: { [string]: { string | number } } = {
    switchWorkspace = { "switch-workspace", 1 },
    moveToWorkspace = { "move-to-workspace", 1 },
    focusColumn = { "focus-column", 1 },
    moveColumnToWorkspace = { "move-column-to-workspace", 1 },
    focusWindowInColumn = { "focus-window-in-column", 0 },
    moveColumnToIndex = { "move-column-to-index", 0 },
    switchWorkspaceSlot = { "switch-workspace slot", 0 },
    moveToWorkspaceSlot = { "move-to-workspace slot", 0 },
    toggleScratchpad = { "scratchpad toggle", 0 },
    assignFocusedWindowToScratchpad = { "scratchpad assign", 0 },
    setVisibleContainers = { "set-visible-containers", 0 },
}

-- `base.<word>` -> command .. " " .. word, for the words listed.
local DIRECTIONS: { [string]: string | boolean } = { left = true, right = true, up = true, down = true }
local WORDED: { [string]: { command: string, words: { [string]: string | boolean } } } = {
    focus = { command = "focus", words = DIRECTIONS },
    move = { command = "move", words = DIRECTIONS },
    moveColumn = { command = "move-column", words = DIRECTIONS },
    alignColumn = { command = "align-column", words = { left = true, center = true, right = true } },
    moveWindowToMonitor = { command = "move-to-monitor", words = DIRECTIONS },
    preselect = { command = "preselect", words = DIRECTIONS },
    resizeInDirection = { command = "resize-direction", words = DIRECTIONS },
    resizeGrow = { command = "resize", words = { horizontal = "horizontal grow", vertical = "vertical grow" } },
    resizeShrink = { command = "resize", words = { horizontal = "horizontal shrink", vertical = "vertical shrink" } },
    resizeFocusedWindow = { command = "resize-focused", words = { grow = true, shrink = true } },
    openCommandPalette = { command = "open-command-palette", words = {
        windows = true, menu = true, clipboard = true, commands = true, applications = true, files = true } },
    windowSwitcher = { command = "window-switcher next", words = {
        activeWorkspace = "active-workspace", visibleWorkspaces = "visible-workspaces", allWorkspaces = "all-workspaces" } },
}

-- A word that is safe to pass as one argument: no spaces or quotes.
local function plainWord(s: string): boolean
    return string.match(s, "^[A-Za-z0-9._-]+$") ~= nil
end

function run.command(id: string?): string?
    if type(id) ~= "string" or id == "" then return nil end
    local fixed = FIXED[id]
    if fixed then return fixed end
    local base, suffix = string.match(id, "^([^.]+)%.(.+)$")
    if not base or not suffix then return nil end

    local numbered = NUMBERED[base]
    local n = tonumber(string.match(suffix, "^[0-9]+$"))
    if numbered and n then
        local value = n + (numbered[2] :: number)
        if value < 1 then return nil end
        return string.format("%s %d", numbered[1] :: string, value)
    end

    local worded = WORDED[base]
    local word = worded and worded.words[suffix]
    if word then
        return worded.command .. " " .. (if type(word) == "string" then word else suffix)
    end

    -- Shell widgets and OmniShell apps carry their name in the id.
    if not plainWord(suffix) then return nil end
    if base == "toggleShellWidget" then return "shell toggle " .. suffix end
    if base == "openShellApp" then return "app-open " .. suffix end
    if base == "newShellAppWindow" then return "app-new-window " .. suffix end
    return nil
end

-- Switching to a workspace from the Workspaces card, by its name. OmniWM splits a command on
-- whitespace and has no quoting, so a name with a space or a quote can't be passed.
function run.workspace(name: string?): string?
    if type(name) ~= "string" or name == "" or string.find(name, "[ \t\r\n\f\v\"'\\]") then return nil end
    return "workspace focus-name " .. name
end

-- A row's command for the query's terms: its own, or for a series row ("Go to workspace 1–9",
-- id "switchWorkspace") the member the query names. Its key names it ("hyper 2" ->
-- switchWorkspace.1), and so does a name of its key that no other member's key has ("left" for
-- ←, not "arrow"), or the word the row shows for it ("left" in "Focus left/down/up/right", "3"
-- in "Move column to index 1–9" on F1–F9). The key itself wins over the other two.
local function rowCommand(r: any, terms: { string }): string?
    local own = run.command(r.actionID)
    if own or not r.seriesIDs then return own end
    local keys = r.seriesKeys or {}
    local has: { [string]: boolean } = {}
    for _, t in terms do
        has[t] = true
    end
    for i, key in keys do
        if has[search.fold(key)] then return run.command(r.seriesIDs[i]) end
    end
    local count: { [string]: number } = {}
    for _, key in keys do
        local seen: { [string]: boolean } = {}
        for _, n in search.names(key) do
            if not seen[n] then count[n] = (count[n] or 0) + 1; seen[n] = true end
        end
    end
    for i, key in keys do
        for _, n in search.names(key) do
            if count[n] == 1 and has[n] then return run.command(r.seriesIDs[i]) end
        end
        local word = r.seriesWords and r.seriesWords[i]
        if word and has[search.fold(word)] then return run.command(r.seriesIDs[i]) end
    end
    return nil
end

-- The label as the sheet shows it, folded: a family member drops its family's prefix
-- ("Palette: windows" is listed as "windows").
local function shownLabel(r: any): string
    local action = r.action or ""
    local family = catalog.families[string.match(r.actionID or "", "^[^.]*") or ""]
    if family then
        local prefix = family .. ": "
        if string.sub(action, 1, #prefix) == prefix then action = string.sub(action, #prefix + 1) end
    end
    return search.fold(action)
end

-- The row Return runs: the first runnable, active row in the order the sheet lists them (the
-- card for the mode that is on first). A row whose label starts with `query` wins; then a
-- workspace whose name is the query; then the first row that only matches it; then the first
-- workspace. A query with nothing to search for (spaces, "+") runs nothing.
-- Returns the command and the row's action id (or "workspace:<name>").
function run.first(groups: { any }, workspaces: { any }, focus: string?, query: string?): (string?, string?)
    local terms: { string } = {}
    if query ~= nil then
        terms = search.terms(query)
        if #terms == 0 then return nil, nil end
    end
    local ordered = {}
    for _, g in groups do
        if g.title == focus then table.insert(ordered, 1, g) else table.insert(ordered, g) end
    end
    local prefix = search.fold(string.match(query or "", "^[ \t]*(.-)[ \t]*$") or "")
    local fallback, fallbackID = nil, nil
    for _, g in ordered do
        for _, r in g.rows do
            local command = if r.inactive then nil else rowCommand(r, terms)
            if command then
                if prefix == "" or string.sub(shownLabel(r), 1, #prefix) == prefix then return command, r.actionID end
                if not fallback then fallback, fallbackID = command, r.actionID end
            end
        end
    end
    if prefix ~= "" then
        for _, w in workspaces do
            local command = run.workspace(w.name)
            if command and search.fold(w.name) == prefix then return command, "workspace:" .. w.name end
        end
    end
    if fallback then return fallback, fallbackID end
    for _, w in workspaces do
        local command = run.workspace(w.name)
        if command then return command, "workspace:" .. w.name end
    end
    return nil, nil
end

return run
