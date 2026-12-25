--!nonstrict
--!nolint FunctionUnused
-- (render and trigger are called by OmniShell, not from this file.)
-- Island root: Signpost's cheat sheet and column map.
-- This file only hands OmniShell's globals to root.luau, which builds everything (so tests can
-- run it with fakes); the layers are overlays and sheetlayer.
-- Driven by triggers (any tool or init.luau):
--   omniwmctl shell trigger signpost style <glass|solid>   kept across restarts
--   omniwmctl shell trigger signpost sheet <toggle|open|close>   the cheat sheet (Hyper+/, bound by setup.luau);
--                                               click a row, or type and press Return, to run it
--   omniwmctl shell trigger signpost mode <name>       keyboard mode (setup.luau sends it)
-- The island envelope covers the whole display (shell.luau); empty areas pass clicks through.
-- On niri workspaces a column map shows briefly at the bottom when the focused column changes
-- (shell var signpost.columnMap = "off" turns it off); with Visible Containers on, the columns
-- that fit on screen are half lit.

local root = require("@self/root")({ ui = ui, omniwm = omniwm, json = json })

function render(ctx)
    return root.render(ctx)
end

function trigger(ctx, event)
    root.trigger(ctx, event)
end
