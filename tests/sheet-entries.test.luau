-- Run: tests/run.sh (or: luau tests/sheet-entries.test.luau)
-- Ported from ~/Projects/tilecue/Tests/TileCueCoreTests/SheetEntryTests.swift.
local entries = require("../shell/widgets/signpost/sheet/entries")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local function same(a: any, b: any): boolean
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in a do
        if not same(v, b[k]) then return false end
    end
    for k in b do
        if a[k] == nil then return false end
    end
    return true
end

local row = entries.row
local function shortcut(r: any, shifted: any?): any
    return { kind = "shortcut", row = r, shifted = shifted }
end
local function plain(rows: { any }): { any }
    local out = {}
    for _, r in rows do table.insert(out, shortcut(r)) end
    return out
end

local p = row("Hyper R", "Cycle column width", "cycleSizeForward")
local s = row("Hyper ⇧ R", "Cycle column width back", "cycleSizeBackward")
check("foldsShiftVariantUnderPlainShortcut", same(entries.make({ p, s }), { shortcut(p, s) }))

local rows = { row("Hyper R", "Cycle"), row("Hyper ⇧ M", "Fill") }
check("leavesUnrelatedShiftShortcutAlone", same(entries.make(rows), plain(rows)))

rows = {
    row("Hyper W", "Palette: windows", "openCommandPalette.windows"),
    row("Hyper X", "Palette: commands", "openCommandPalette.commands"),
    row("Hyper Q", "Close", "closeFocusedWindow"),
}
check("foldsFamilyWithSharedModifiers", same(entries.make(rows), {
    { kind = "family", name = "Palette", modifiers = "Hyper", members = {
        row("W", "windows", "openCommandPalette.windows"),
        row("X", "commands", "openCommandPalette.commands"),
    } },
    shortcut(rows[3]),
}))

rows = {
    row("Hyper W", "Find a window", "openCommandPalette.windows"),
    row("Hyper X", "Palette: commands", "openCommandPalette.commands"),
}
local lookalikes = { row("Hyper A", "Note: one", "a"), row("Hyper B", "Note: two", "b") }
check("familyFollowsIdsNotLabels", same(entries.make(rows), {
    { kind = "family", name = "Palette", modifiers = "Hyper", members = {
        row("W", "Find a window", "openCommandPalette.windows"),
        row("X", "commands", "openCommandPalette.commands"),
    } },
}) and same(entries.make(lookalikes), plain(lookalikes)))

rows = {
    row("⌘ ⇥", "Window switcher: this workspace", "windowSwitcher.activeWorkspace"),
    row("⌥ ⇥", "Window switcher: all workspaces", "windowSwitcher.allWorkspaces"),
}
check("familyWithoutSharedModifiersKeepsFullKeys", same(entries.make(rows), {
    { kind = "family", name = "Window switcher", modifiers = "", members = {
        row("⌘ ⇥", "this workspace", "windowSwitcher.activeWorkspace"),
        row("⌥ ⇥", "all workspaces", "windowSwitcher.allWorkspaces"),
    } },
}))

local only = row("Hyper W", "Palette: windows", "openCommandPalette.windows")
check("singleFamilyMemberStaysAShortcut", same(entries.make({ only }), { shortcut(only) }))

rows = { row("Hyper ↑", "Previous workspace", "switchWorkspace.previous"), row("Hyper ↓", "Next workspace", "switchWorkspace.next") }
check("foldsNextAndPreviousIntoOneLine", same(entries.make(rows), {
    { kind = "pair", action = "Next / previous workspace", modifiers = "Hyper", next = "↓", previous = "↑",
        nextID = "switchWorkspace.next", previousID = "switchWorkspace.previous" },
}))

rows = { row("Hyper ↓", "Workspace down", "switchWorkspace.next"), row("Hyper ↑", "Previous workspace", "switchWorkspace.previous") }
check("relabelledPairKeepsBothLabels", same(entries.make(rows), {
    { kind = "pair", action = "Workspace down / Previous workspace", modifiers = "Hyper", next = "↓", previous = "↑",
        nextID = "switchWorkspace.next", previousID = "switchWorkspace.previous" },
}))

rows = { row("Hyper ↓", "Next workspace", "switchWorkspace.next"), row("Control ↑", "Previous workspace", "switchWorkspace.previous") }
check("keepsPairApartWhenModifiersDiffer", same(entries.make(rows), plain(rows)))

local nx = row("Hyper ⇥", "Next monitor", "focusMonitorNext")
local pv = row("Hyper ⇧ ⇥", "Previous monitor", "focusMonitorPrevious")
check("shiftVariantWinsOverPair", same(entries.make({ nx, pv }), { shortcut(nx, pv) }))

rows = {
    row("Hyper N", "Next monitor", "focusMonitorNext"),
    row("Hyper P", "Previous monitor", "focusMonitorPrevious"),
    row("Hyper ⇧ P", "Move to monitor", "moveWindowToMonitor"),
}
check("pairLeavesSecondRowWithItsShiftVariant", same(entries.make(rows), { shortcut(rows[1]), shortcut(rows[2], rows[3]) }))

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: sheet-entries")
