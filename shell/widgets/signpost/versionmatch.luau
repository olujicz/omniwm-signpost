--!nonstrict
-- The version match: the config half publishes its version in the shell var
-- signpost.configVersion. When it differs from this widget's, the cheat sheet shows a tag in its
-- header and the log says so once.

local VERSION = require("./version")

local versionmatch = {}

versionmatch.VERSION = VERSION

-- The cheat sheet's header tag, or nil: { text, symbol, help, accent }.
function versionmatch.tag(configVersion: string?): any
    if configVersion and configVersion ~= "" and configVersion ~= VERSION then
        return { text = "Reinstall", symbol = "arrow.clockwise.circle", accent = "amber",
            help = "Config " .. configVersion .. ", widget " .. VERSION .. ": run install.sh again" }
    end
    return nil
end

-- A function to call on every render: returns the tag and logs each mismatch once. An install
-- writes the widget first, so one line during an upgrade is normal.
function versionmatch.checker(omniwm)
    local logged = nil -- the config version a mismatch was logged for
    return function(ctx): any
        local configVersion = (ctx.data.vars or {})["signpost.configVersion"]
        local tag = versionmatch.tag(configVersion)
        if tag and logged ~= configVersion then
            logged = configVersion
            omniwm.log("signpost: config " .. configVersion .. " and widget " .. VERSION
                .. " differ; if the cheat sheet shows Reinstall, run install.sh again")
        end
        return tag
    end
end

return versionmatch
