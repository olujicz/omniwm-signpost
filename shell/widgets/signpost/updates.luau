--!nonstrict
-- A newer version, and the version match. The config half checks for updates (updatecheck.luau,
-- with `signpost-update --check`) and publishes a newer version in the shell var
-- signpost.updateAvailable; this widget shows a notice once for each such version, and the
-- signpost-update bar widget shows a button. It also warns when the config half (which publishes
-- signpost.configVersion) and this widget come from different versions.
-- The cheat sheet shows either as a tag in its header (`checker.render` returns it).
-- Pure helpers on the module; `updates.checker(deps, present)` keeps what was shown.

local message = require("./message")
local VERSION = require("./version")

local updates = {}

updates.VERSION = VERSION

-- The init.luau command that runs signpost-update (core.luau registers it, fromWidgets).
updates.COMMAND = "Signpost: Update"

-- Key in omniwm.store: the newer version a notice was shown for.
local NOTIFIED = "updateNotified"

-- Runs init.luau command `name` from a click. OmniWM 0.9 takes such a click only from a bar,
-- popout or drawer, not from an island, and raises an error: then the click opens the command
-- palette's commands instead, where the command is.
function updates.invoke(omniwm, name: string)
    if not pcall(omniwm.invokeFlexCommand, name) then
        omniwm.run("open-command-palette commands")
    end
end

-- "1.2.3" or "v1.2.3" to { 1, 2, 3 }; anything else (a pre-release, a stray tag) to nil.
function updates.parse(v: any): { number }?
    if type(v) ~= "string" then return nil end
    local a, b, c = string.match(v, "^v?([0-9]+)%.([0-9]+)%.([0-9]+)$")
    if not a then return nil end
    return { tonumber(a) :: number, tonumber(b) :: number, tonumber(c) :: number }
end

-- Whether version `a` is newer than `b`. An unreadable one is never newer.
function updates.newer(a: any, b: any): boolean
    local x, y = updates.parse(a), updates.parse(b)
    if not x or not y then return false end
    for i = 1, 3 do
        if x[i] ~= y[i] then return x[i] > y[i] end
    end
    return false
end

-- The newer version the config half published, or nil.
function updates.available(vars: any): string?
    local v = vars and vars["signpost.updateAvailable"]
    if updates.newer(v, VERSION) then return v end
    return nil
end

function updates.updateNotice(latest: string): message.Notice
    return (message.check({
        title = "Signpost " .. latest .. " is out",
        text = "You have " .. VERSION .. " · click, then Signpost: Update",
        symbol = "arrow.down.circle", accent = "blue", seconds = 15, command = updates.COMMAND,
    })) :: message.Notice
end

function updates.mismatchNotice(configVersion: string): message.Notice
    return (message.check({
        title = "Signpost needs a reinstall",
        text = "Config " .. configVersion .. ", widget " .. VERSION,
        detail = "Run install.sh again from your checkout",
        symbol = "arrow.clockwise.circle", accent = "amber", seconds = 12,
    })) :: message.Notice
end

-- The cheat sheet's header tag, or nil: { text, symbol, help, accent, command? }.
function updates.tag(configVersion: string?, latest: string?): any
    if configVersion and configVersion ~= VERSION then
        return { text = "Reinstall", symbol = "arrow.clockwise.circle", accent = "amber",
            help = "Config " .. configVersion .. ", widget " .. VERSION .. ": run install.sh again" }
    end
    if latest then
        return { text = latest .. " is out", symbol = "arrow.down.circle", accent = "blue",
            help = "You have " .. VERSION .. ". Click, then choose Signpost: Update", command = updates.COMMAND }
    end
    return nil
end

-- `deps` = { omniwm }. `present(ctx, notice)` shows a notice on that display if it is for it
-- (noticelayer.present).
function updates.checker(deps, present)
    local omniwm = deps.omniwm
    local s = {
        ctxs = {}, -- the latest ctx of each display, to show a notice from a timer
        mismatch = nil, -- the config version already warned about
        announced = nil, -- the newer version already looked at this session
    }
    local checker = {}

    local function showAll(notice)
        for _, c in s.ctxs do
            present(c, notice)
        end
    end

    -- Not from inside render: a moment later, on whichever display it is for.
    local function later(notice)
        omniwm.after(1, function() showAll(notice) end)
    end

    -- Called on every render: remembers the display, shows a notice once for a newer version and
    -- for a version mismatch, and returns the sheet's tag (or nil).
    function checker.render(ctx): any
        local vars = ctx.data.vars or {}
        local island = ctx.data.island
        if island then s.ctxs[tostring(island.display)] = ctx end

        local latest = updates.available(vars)
        if latest and s.announced ~= latest then
            s.announced = latest
            if omniwm.store.get(NOTIFIED) ~= latest then
                omniwm.store.set(NOTIFIED, latest)
                later(updates.updateNotice(latest))
            end
        end

        local configVersion = vars["signpost.configVersion"]
        if type(configVersion) ~= "string" or configVersion == "" then configVersion = nil end
        if configVersion and configVersion ~= VERSION and s.mismatch ~= configVersion then
            s.mismatch = configVersion
            omniwm.log("signpost: config " .. configVersion .. " and widget " .. VERSION
                .. " differ; run install.sh again")
            later(updates.mismatchNotice(configVersion))
        end
        return updates.tag(configVersion, latest)
    end

    return checker
end

return updates
