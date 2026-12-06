--!nonstrict
--!nolint FunctionUnused
-- (render is called by OmniShell, not from this file.)
-- Signpost's update button for the workspace bar: nothing while Signpost is up to date; when a
-- newer version is out (the shell var signpost.updateAvailable, which Signpost's config half
-- publishes after its daily check), an arrow that updates on a click. A click on a bar can run
-- an init.luau command, which the island's notices can't, so this is one click from a new
-- version to the update. Add "signpost-update" to `leading`, `center` or `trailing` in
-- shell/shell.luau, or with Add Widget… in Settings › Styles & Widgets › Bar.
-- The look and the click are in button.luau, so tests can build them with fakes.

local button = require("@self/button")
-- The style's library, as the bundled bar widgets use it; a style without one gets a plain button.
local ok, look = pcall(require, "../lib/look")

function render(ctx)
    return button.render(ctx, ui, omniwm, if ok then look else nil)
end
