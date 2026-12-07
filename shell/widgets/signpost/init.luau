--!nonstrict
--!nolint FunctionUnused
-- (render and trigger are called by OmniShell, not from this file.)
-- Island root: short notices under the menu bar, the shell version of TileCue's notices.
-- This file only hands OmniShell's globals to root.luau, which builds everything (so tests can
-- run it with fakes); the layers are noticelayer, overlays and sheetlayer.
-- Driven by triggers (any tool, init.luau or the signpost-notice command):
--   omniwmctl shell trigger signpost show '<json>'   fields: title (required), text, detail, bundle,
--                                               symbol, accent, look, seconds, display
--   omniwmctl shell trigger signpost look <pill|glass|banner|chip|hud>   default look, kept across restarts
--   omniwmctl shell trigger signpost style <glass|solid>   kept across restarts
--   omniwmctl shell trigger signpost hide
--   omniwmctl shell trigger signpost alert '<json>'  a large card in the middle of every display
--                                               until answered; fields: title (required), text,
--                                               detail, symbol, accent, url, button, start, until,
--                                               display (alert.luau)
--   omniwmctl shell trigger signpost alert off
--   omniwmctl shell trigger signpost sheet <toggle|open|close>   the cheat sheet (Hyper+/, bound by setup.luau);
--                                               click a row, or type and press Return, to run it
--   omniwmctl shell trigger signpost mode <name>       keyboard mode (setup.luau sends it)
--   omniwmctl shell trigger signpost meeting <off|json>   meeting-mode chip (setup.luau sends it);
--                                               fields: app, bundle, display
-- Without `display` a notice shows on the focused display only. With windowX/Y/W/H (display
-- top-left points; init.luau sends them) it sits at the bottom of that window (top with shell
-- var signpost.noticePosition = "top"), else at the top of the display.
-- The island envelope covers the whole display (shell.luau); empty areas pass clicks through.
-- On niri workspaces a column map shows briefly at the bottom when the focused column changes
-- (shell var signpost.columnMap = "off" turns it off); with Visible Containers on, the columns
-- that fit on screen are half lit.
-- Components listed under `island.components` in shell.luau show in a strip at the top of the
-- display, split around the notch; click one to open its expanded view below.

local root = require("@self/root")({ ui = ui, omniwm = omniwm, json = json })

function render(ctx)
    return root.render(ctx)
end

function trigger(ctx, event)
    root.trigger(ctx, event)
end
