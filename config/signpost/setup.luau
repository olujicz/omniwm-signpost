-- Signpost for OmniWM: window notices and a keyboard cheat sheet, in one shell widget.
-- In init.luau, once:
--   require("./signpost/setup")({ notices = true, cheatSheet = true })
--
-- Options (all optional; a wrong type is logged and its default used):
--   notices        window notices: tiled <-> floating, Hyper+I for the focused window (default true)
--   cheatSheet     Hyper+/ cheat sheet built from settings.luau (default true)
--   noticeOwnToggles  a notice after your own float/tile toggle too (default true)
--   noticeOpenedElsewhere  "Opened on 3 · Slack" when a new window lands out of sight (default true)
--   sheetFollowsLayout  dim keys that only work in the other layout, niri or dwindle (default true)
--   sheetFollowsMode  in Window mode the sheet opens with that card first (default true)
--   keys           { windowState = "I", cheatSheet = "/" }: the keys after Hyper
--   hyper          modifiers for Hyper (default: settings.general.hyperKeyModifiers)
--   settings       the settings table (default: require("../settings"))
--   hide           action ids or bases to leave off the sheet, e.g. { "switchWorkspace" }
--   labels         id -> what the sheet calls it, e.g. { ["toggleOverview"] = "Overview" }
--   showWorkspaces show the Workspaces card (default true)
--   showFloating   show the "Always floating" apps (default true)

return require("./core").make(omniwm)
