--!nonstrict
-- The version match: the config half publishes its version in the shell var
-- signpost.configVersion, and this widget warns once when it differs from its own, with a notice
-- and a log line. The cheat sheet shows it as a tag in its header (`checker.render` returns it).
-- Pure helpers on the module; `versionmatch.checker(deps, present)` keeps what was shown.

local message = require("./message")
local context = require("./context")
local VERSION = require("./version")

local versionmatch = {}

versionmatch.VERSION = VERSION
versionmatch.WAIT = 3 -- seconds: the config half republishes its version a second after it loads

function versionmatch.mismatchNotice(configVersion: string): message.Notice
    return (message.check({
        title = "Signpost needs a reinstall",
        text = "Config " .. configVersion .. ", widget " .. VERSION,
        detail = "Run install.sh again from your checkout",
        symbol = "arrow.clockwise.circle", accent = "amber", seconds = 12,
    })) :: message.Notice
end

-- The cheat sheet's header tag, or nil: { text, symbol, help, accent }.
function versionmatch.tag(configVersion: string?): any
    if configVersion and configVersion ~= VERSION then
        return { text = "Reinstall", symbol = "arrow.clockwise.circle", accent = "amber",
            help = "Config " .. configVersion .. ", widget " .. VERSION .. ": run install.sh again" }
    end
    return nil
end

-- `deps` = { omniwm }. `present(ctx, notice, opts)` shows a notice on that display if it is for
-- it (noticelayer.present) and says whether it did. The notice is polite: it waits while another
-- notice is up, and one that a later notice replaces counts as not shown.
function versionmatch.checker(deps, present)
    local omniwm = deps.omniwm
    local s = {
        logged = nil, -- the config version a mismatch was logged for
        mismatch = nil, -- the config version a mismatch notice was shown for
        pending = {}, -- displays waiting for their timer
    }
    local checker = {}

    -- Not from inside render: a few seconds later, on this render's display, if its island can be
    -- seen (a fullscreen app may hide it), the notice is for it, and the versions still differ.
    -- An install writes the widget first, so for a moment the new widget sees the old config's
    -- version: the config half republishes its own a second after it reloads. Each display arms
    -- its own timer and touches only its own ctx: OmniShell lets an instance read no other
    -- display's data. A gone display's timer never comes back, so nothing is kept for it.
    local function later(ctx, version: string)
        local island = ctx.data.island
        if not island then return end
        local key = context.displayKey(ctx)
        if s.pending[key] then return end
        s.pending[key] = true
        local timer = omniwm.after(versionmatch.WAIT, function()
            s.pending[key] = nil
            local vars = ctx.data and ctx.data.vars
            if s.mismatch == version or not vars or vars["signpost.configVersion"] ~= version then return end
            if s.logged ~= version then
                s.logged = version
                omniwm.log("signpost: config " .. version .. " and widget " .. VERSION .. " differ; run install.sh again")
            end
            local now = ctx.data and ctx.data.island
            local shown = now ~= nil and now.visible ~= false
                and present(ctx, versionmatch.mismatchNotice(version), { polite = true, onReplaced = function()
                    if s.mismatch == version then s.mismatch = nil end
                end })
            if shown then s.mismatch = version end
        end)
        if not timer then s.pending[key] = nil end
    end

    -- Called on every render: logs and shows a notice once for a version mismatch, and returns the
    -- sheet's tag (or nil).
    function checker.render(ctx): any
        local vars = ctx.data.vars or {}
        local configVersion = vars["signpost.configVersion"]
        if type(configVersion) ~= "string" or configVersion == "" then configVersion = nil end
        if configVersion and configVersion ~= VERSION and s.mismatch ~= configVersion then
            later(ctx, configVersion)
        end
        return versionmatch.tag(configVersion)
    end

    return checker
end

return versionmatch
