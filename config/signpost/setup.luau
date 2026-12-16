-- Signpost for OmniWM: window notices and a keyboard cheat sheet, in one shell widget.
-- In init.luau, once:
--   require("./signpost/setup")()
--
-- Options go in the parentheses, all optional; a wrong type is logged and its default used:
-- https://github.com/olujicz/omniwm-signpost/blob/main/docs/configuration.md

return require("./core").make(omniwm)
