-- Run: tests/run.sh (or: luau tests/sheet-run.test.luau)
local run = require("../shell/widgets/signpost/sheet/run")

local failures = 0
local function eq(name: string, got: any, want: any)
    if got ~= want then
        failures += 1
        print("FAIL " .. name .. ": got " .. tostring(got) .. ", want " .. tostring(want))
    end
end

-- Fixed ids.
eq("toggleFloating", run.command("toggleFocusedWindowFloating"), "toggle-focused-window-floating")
eq("cycleSizeForward", run.command("cycleSizeForward"), "cycle-size forward")
eq("focusMonitorPrevious", run.command("focusMonitorPrevious"), "focus-monitor prev")
eq("switchWorkspace.previous", run.command("switchWorkspace.previous"), "switch-workspace prev")
eq("workspaceBar", run.command("toggleWorkspaceBarVisibility"), "toggle-workspace-bar")
eq("modeEscape", run.command("signpost.modeEscape"), "exit-keyboard-mode")

-- Zero-based ids become one-based numbers; one-based ids stay.
eq("switchWorkspace.0", run.command("switchWorkspace.0"), "switch-workspace 1")
eq("moveToWorkspace.2", run.command("moveToWorkspace.2"), "move-to-workspace 3")
eq("focusColumn.8", run.command("focusColumn.8"), "focus-column 9")
eq("moveColumnToWorkspace.0", run.command("moveColumnToWorkspace.0"), "move-column-to-workspace 1")
eq("focusWindowInColumn.1", run.command("focusWindowInColumn.1"), "focus-window-in-column 1")
eq("moveColumnToIndex.3", run.command("moveColumnToIndex.3"), "move-column-to-index 3")
eq("scratchpad toggle", run.command("toggleScratchpad.10"), "scratchpad toggle 10")
eq("scratchpad assign", run.command("assignFocusedWindowToScratchpad.2"), "scratchpad assign 2")
eq("slot", run.command("switchWorkspaceSlot.4"), "switch-workspace slot 4")
eq("slot zero", run.command("switchWorkspaceSlot.0"), nil)

-- Words.
eq("focus.left", run.command("focus.left"), "focus left")
eq("move.up", run.command("move.up"), "move up")
eq("moveWindowToMonitor.right", run.command("moveWindowToMonitor.right"), "move-to-monitor right")
eq("centerColumn (OmniWM 0.9)", run.command("centerColumn"), "center-column")
eq("alignColumn.left", run.command("alignColumn.left"), "align-column left")
eq("alignColumn.center", run.command("alignColumn.center"), "align-column center")
eq("alignColumn.right", run.command("alignColumn.right"), "align-column right")
eq("alignColumn.middle", run.command("alignColumn.middle"), nil)
eq("setCenterFocusedColumn.never", run.command("setCenterFocusedColumn.never"), "set-center-focused-column never")
eq("setCenterFocusedColumn.onOverflow", run.command("setCenterFocusedColumn.onOverflow"), "set-center-focused-column on-overflow")
eq("setCenterFocusedColumn.sometimes", run.command("setCenterFocusedColumn.sometimes"), nil)
eq("resizeGrow.vertical", run.command("resizeGrow.vertical"), "resize vertical grow")
eq("resizeFocusedWindow.shrink", run.command("resizeFocusedWindow.shrink"), "resize-focused shrink")
eq("palette mode", run.command("openCommandPalette.clipboard"), "open-command-palette clipboard")
eq("switcher", run.command("windowSwitcher.allWorkspaces"), "window-switcher next all-workspaces")
eq("unknown word", run.command("focus.sideways"), nil)
eq("shell widget", run.command("toggleShellWidget.clock"), "shell toggle clock")
eq("shell app", run.command("openShellApp.example"), "app-open example")
eq("shell app spaces", run.command("openShellApp.a b"), nil)

-- Not runnable from the sheet.
eq("undo", run.command("undo"), nil)
eq("setWindowMark", run.command("setWindowMark"), nil)
eq("openApp", run.command("openApp.com.apple.Safari"), nil)
eq("moveWorkspaceToMonitor", run.command("moveWorkspaceToMonitor.left"), nil)
eq("signpost key", run.command("signpost.cheatSheet"), nil)
eq("series base", run.command("switchWorkspace"), nil)
eq("empty", run.command(""), nil)
eq("nil", run.command(nil), nil)

-- Workspaces.
eq("workspace", run.workspace("3"), "workspace focus-name 3")
eq("workspace spaces", run.workspace("my ws"), nil)

-- Return runs the first runnable, active row; the mode card first.
local groups = {
    { title = "Focus", rows = {
        { actionID = "switchWorkspace" }, -- a collapsed series
        { actionID = "focus.left", inactive = true },
        { actionID = "focusPrevious" },
    } },
    { title = "Window mode", rows = { { actionID = "move.left" } } },
}
local command, id = run.first(groups, {}, nil)
eq("first command", command, "focus previous")
eq("first id", id, "focusPrevious")
command = run.first(groups, {}, "Window mode")
eq("mode card first", command, "move left")
command, id = run.first({}, { { name = "2" } }, nil)
eq("workspace fallback", command, "workspace focus-name 2")
eq("workspace fallback id", id, "workspace:2")
local both = { { title = "Floating", rows = {
    { actionID = "toggleFloatingFocus", action = "Focus floating ⇄ tiled" },
    { actionID = "toggleFocusedWindowFloating", action = "Float / tile window" },
} } }
eq("label prefix wins", (run.first(both, {}, nil, "Float")), "toggle-focused-window-floating")
eq("else first match", (run.first(both, {}, nil, "tiled")), "toggle-floating-focus")
eq("nothing", (run.first({ { title = "X", rows = { { actionID = "undo" } } } }, {}, nil)), nil)


-- Review fixes: nothing to search for runs nothing; series rows; exact workspace names; families.
local runnable = { { title = "Focus", rows = { { actionID = "focusPrevious", action = "Focus previous" } } } }
eq("spaces: nothing", (run.first(runnable, {}, nil, "   ")), nil)
eq("plus: nothing", (run.first(runnable, {}, nil, "+")), nil)
local series = { { title = "Workspaces", rows = {
    { actionID = "switchWorkspace", action = "Go to workspace 1–3", seriesKeys = { "1", "2", "3" },
        seriesIDs = { "switchWorkspace.0", "switchWorkspace.1", "switchWorkspace.2" } },
} } }
command, id = run.first(series, {}, nil, "hyper 2")
eq("series: the key named", command, "switch-workspace 2")
eq("series: marks the row", id, "switchWorkspace")
eq("series: no key named, nothing", (run.first(series, {}, nil, "workspace")), nil)
command, id = run.first(series, { { name = "1" }, { name = "2" } }, nil, "2")
eq("exact workspace name beats a row that only matches", command, "workspace focus-name 2")
eq("exact workspace id", id, "workspace:2")
local palette = { { title = "Tools", rows = {
    { actionID = "focusPrevious", action = "Focus previous windows" },
    { actionID = "openCommandPalette.windows", action = "Palette: windows" },
} } }
eq("family label without its prefix", (run.first(palette, {}, nil, "windows")), "open-command-palette windows")
local folded = { { title = "X", rows = {
    { actionID = "focusPrevious", action = "Fokus" },
    { actionID = "toggleOverview", action = "Öffnen" },
} } }
eq("prefix folds accents and case", (run.first(folded, {}, nil, "offnen")), "toggle-overview")
eq("workspace non-ASCII", run.workspace("Čet"), "workspace focus-name Čet")
eq("workspace quote", run.workspace("a'b"), nil)
eq("workspace empty", run.workspace(""), nil)

-- Series rows built from real bindings: a member runs by its key's name or the word the row shows.
local groups = require("../shell/widgets/signpost/sheet/groups")
local function built(pairs: { { string } }): { any }
    local hk = {}
    for _, p in pairs do
        table.insert(hk, { id = p[1], binding = p[2] })
    end
    return groups.build(hk, {}, {}, "Control+Option+Command")
end
local arrows = built({ { "focus.left", "Hyper+Left Arrow" }, { "focus.down", "Hyper+Down Arrow" },
    { "focus.up", "Hyper+Up Arrow" }, { "focus.right", "Hyper+Right Arrow" } })
eq("arrows: the shown word", (run.first(arrows, {}, nil, "focus left")), "focus left")
eq("arrows: the key's name", (run.first(arrows, {}, nil, "hyper right")), "focus right")
eq("arrows: the glyph", (run.first(arrows, {}, nil, "↓")), "focus down")
eq("arrows: a name every member has, nothing", (run.first(arrows, {}, nil, "arrow")), nil)
local letters = built({ { "focus.left", "Hyper+H" }, { "focus.down", "Hyper+J" }, { "focus.up", "Hyper+K" }, { "focus.right", "Hyper+L" } })
eq("letters: the shown word", (run.first(letters, {}, nil, "up")), "focus up")
eq("letters: the key", (run.first(letters, {}, nil, "hyper l")), "focus right")
local fkeys = built({ { "moveColumnToIndex.1", "Hyper+F1" }, { "moveColumnToIndex.2", "Hyper+F2" }, { "moveColumnToIndex.3", "Hyper+F3" } })
eq("F keys: the shown number", (run.first(fkeys, {}, nil, "position 3")), "move-column-to-index 3")
eq("F keys: the key", (run.first(fkeys, {}, nil, "f2")), "move-column-to-index 2")
local digits = built({ { "switchWorkspace.0", "Hyper+1" }, { "switchWorkspace.1", "Hyper+2" }, { "switchWorkspace.2", "Hyper+3" } })
eq("digits: the key", (run.first(digits, {}, nil, "hyper 2")), "switch-workspace 2")

if failures > 0 then
    error(failures .. " failure(s) in sheet-run")
end
print("ok: sheet-run")
