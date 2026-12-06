--!nonstrict
-- Update check and version match. Once a day the widget reads the repository's version tags
-- from GitHub (settings.luau declares the host; OmniWM asks you first) and shows a notice once
-- for each newer version. It also warns when the config half (signpost/, which publishes
-- signpost.configVersion) and this widget come from different versions.
-- The cheat sheet shows either as a tag in its header (`checker.render` returns it).
-- setup{ updateCheck = false } sets signpost.updateCheck = "off": no requests at all.
-- Pure helpers on the module; `updates.checker(deps, present)` holds the timers and requests.

local message = require("./message")
local VERSION = require("./version")

local updates = {}

updates.VERSION = VERSION
updates.URL = "https://api.github.com/repos/olujicz/omniwm-signpost/tags?per_page=100"
updates.DAY = 24 * 60 * 60
updates.HOUR = 60 * 60
updates.STARTUP = 60 -- quiet for a minute after OmniWM loads
-- While OmniWM asks you to allow the request (network_not_approved), try again sooner, a few
-- times, so the check runs soon after you allow it.
updates.ASKING = 2 * 60
updates.ASKING_TRIES = 5

-- Keys in omniwm.store.
local CHECKED, LATEST, NOTIFIED = "updateCheckedAt", "updateLatest", "updateNotified"

-- The init.luau command that runs signpost-update (core.luau registers it, fromWidgets).
updates.COMMAND = "Signpost: Update"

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

-- The newest version among GitHub's tags ({ { name = "v0.6.0" }, … }), without the "v".
function updates.newest(tags: any): string?
    if type(tags) ~= "table" then return nil end
    local best: string? = nil
    for _, tag in tags do
        local name = type(tag) == "table" and tag.name
        local p = updates.parse(name)
        if p and (best == nil or updates.newer(name, best)) then
            best = string.format("%d.%d.%d", p[1], p[2], p[3])
        end
    end
    return best
end

function updates.updateNotice(latest: string): message.Notice
    return (message.check({
        title = "Signpost " .. latest .. " is out",
        text = "You have " .. VERSION .. " · click, then Signpost: Update",
        symbol = "arrow.down.circle", accent = "blue", seconds = 10, command = updates.COMMAND,
    })) :: message.Notice
end

function updates.mismatchNotice(configVersion: string): message.Notice
    return (message.check({
        title = "Signpost needs a reinstall",
        text = "Config " .. configVersion .. ", widget " .. VERSION,
        detail = "Run install.sh again from your checkout",
        symbol = "arrow.clockwise.circle", accent = "amber", seconds = 8,
    })) :: message.Notice
end

-- The cheat sheet's header tag, or nil: { text, symbol, help, accent, command? }.
function updates.tag(configVersion: string?, latest: string?, checking: boolean): any
    if configVersion and configVersion ~= VERSION then
        return { text = "Reinstall", symbol = "arrow.clockwise.circle", accent = "amber",
            help = "Config " .. configVersion .. ", widget " .. VERSION .. ": run install.sh again" }
    end
    if checking and latest and updates.newer(latest, VERSION) then
        return { text = latest .. " is out", symbol = "arrow.down.circle", accent = "blue",
            help = "You have " .. VERSION .. ". Click, then choose Signpost: Update", command = updates.COMMAND }
    end
    return nil
end

-- `deps` = { omniwm, now? }: `now` gives Unix seconds (os.time when not given). `present(ctx,
-- notice)` shows a notice on that display if it is for it (noticelayer.present).
function updates.checker(deps, present)
    local omniwm = deps.omniwm
    local now = deps.now or os.time
    local s = {
        ctxs = {}, -- the latest ctx of each display, to show a notice from a timer
        off = false,
        timer = nil,
        request = nil,
        latest = nil,
        mismatch = nil, -- the config version already warned about
        failed = false, -- a failed request was logged this session
        asking = updates.ASKING_TRIES, -- quick retries left while OmniWM asks
    }
    local checker = {}

    local function showAll(notice)
        for _, c in s.ctxs do
            present(c, notice)
        end
    end

    local tick

    local function fetch(started: number)
        local request, err = omniwm.http({
            url = updates.URL,
            headers = { Accept = "application/vnd.github+json" },
            response = "json", maxBytes = 262144, timeout = 30,
        }, function(result)
            s.request = nil
            if not result.ok then
                -- Denied, offline: try again in an hour, and log it once. Not approved yet
                -- (OmniWM is asking you): try again in a couple of minutes.
                if not s.failed then
                    s.failed = true
                    omniwm.log("signpost: update check: " .. tostring(result.error or result.status))
                end
                if result.error == "network_not_approved" and s.asking > 0 and not s.off then
                    s.asking -= 1
                    if s.timer then s.timer:cancel() end
                    s.timer = omniwm.after(updates.ASKING, tick)
                end
                return
            end
            omniwm.store.set(CHECKED, started)
            local latest = updates.newest(result.json)
            if not latest then return end
            s.latest = latest
            omniwm.store.set(LATEST, latest)
            if updates.newer(latest, VERSION) and omniwm.store.get(NOTIFIED) ~= latest then
                omniwm.store.set(NOTIFIED, latest)
                showAll(updates.updateNotice(latest))
            end
        end)
        if request then
            s.request = request
        elseif not s.failed then
            s.failed = true
            omniwm.log("signpost: update check: " .. tostring(err))
        end
    end

    function tick()
        s.timer = nil
        if s.off then return end
        local t = now()
        local last = tonumber(omniwm.store.get(CHECKED)) or 0
        if not s.request and t - last >= updates.DAY then fetch(t) end
        s.timer = omniwm.after(updates.HOUR, tick)
    end

    -- Called on every render: remembers the display, starts or stops the checks, warns once about
    -- a version mismatch, and returns the sheet's tag (or nil).
    function checker.render(ctx): any
        local vars = ctx.data.vars or {}
        local island = ctx.data.island
        if island then s.ctxs[tostring(island.display)] = ctx end

        s.off = vars["signpost.updateCheck"] == "off"
        if s.off then
            if s.timer then
                s.timer:cancel()
                s.timer = nil
            end
            if s.request then
                s.request:cancel()
                s.request = nil
            end
        elseif not s.timer and not s.request then
            s.timer = omniwm.after(updates.STARTUP, tick)
        end
        if s.latest == nil then
            local saved = omniwm.store.get(LATEST)
            s.latest = if type(saved) == "string" then saved else false
        end

        local configVersion = vars["signpost.configVersion"]
        if type(configVersion) ~= "string" or configVersion == "" then configVersion = nil end
        if configVersion and configVersion ~= VERSION and s.mismatch ~= configVersion then
            s.mismatch = configVersion
            omniwm.log("signpost: config " .. configVersion .. " and widget " .. VERSION
                .. " differ; run install.sh again")
            -- Not from inside render: a moment later, on whichever display it is for.
            omniwm.after(1, function()
                showAll(updates.mismatchNotice(configVersion))
            end)
        end
        return updates.tag(configVersion, s.latest or nil, not s.off)
    end

    return checker
end

return updates
