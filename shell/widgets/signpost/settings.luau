-- The widget's declared capabilities. OmniWM asks you before the first request to a host, and
-- Settings > Network & Permissions changes the answer. setup{ updateCheck = false } stops the
-- requests altogether.
return {
    capabilities = {
        network = { "api.github.com" },
        purpose = "Checks once a day whether a newer Signpost version is out, by reading the version tags of github.com/olujicz/omniwm-signpost.",
    },
}
