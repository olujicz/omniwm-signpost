--!strict
-- Which cheat-sheet card a keyboard mode puts first. (OmniWM shows its own pill for every
-- mode, so Signpost draws none.) Pure; tested by tests/mode.test.luau.

local mode = {}

-- The sheet card to put first and highlight for a mode, when the sheet follows it.
function mode.focusGroup(name: string?, follow: boolean): string?
    if follow and name == "window" then return "Window mode" end
    return nil
end

return mode
