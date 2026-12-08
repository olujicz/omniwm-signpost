--!nonstrict
--!nolint FunctionUnused
-- (render is called by OmniShell, not from this file.)
-- Signpost's update button for the workspace bar: nothing while Signpost is up to date; when an
-- update is out (the shell var signpost.updateAvailable, which Signpost's config half
-- publishes after its daily check), an arrow that updates on a click. A click on a bar can run
-- an init.luau command, which the island's notices can't, so this is one click from a new
-- version to the update. Add "signpost-update" to `leading`, `center` or `trailing` in
-- shell/shell.luau, or with Add Widget… in Settings › Styles & Widgets › Bar.
-- The look and the click are in button.luau, so tests can build them with fakes.

local button = require("@self/button")
-- The style's library, as the bundled bar widgets use it. A plain require: OmniShell resolves it
-- only as a statement of its own (inside pcall it refuses with "require is only available to
-- widgets in the shell folder").
local look = require("../lib/look")
-- The installed version: the Signpost widget's, next to this one in shell/widgets.
local VERSION = require("./signpost/version")

function render(ctx)
    return button.render(ctx, ui, omniwm, look, VERSION)
end
