--!nonstrict
-- An update, and the version match. The config half checks for updates (updatecheck.luau,
-- with `signpost-update --check`) and publishes the version to update to in the shell var
-- signpost.updateAvailable; this widget shows a notice once for each such version, and the
-- signpost-update bar widget shows a button. It also warns when the config half (which publishes
-- signpost.configVersion) and this widget come from different versions.
-- The cheat sheet shows either as a tag in its header (`checker.render` returns it).
-- Pure helpers on the module; `updates.checker(deps, present)` keeps what was shown.

local message = require("./message")
local context = require("./context")
local VERSION = require("./version")

local updates = {}

updates.VERSION = VERSION

-- The init.luau command that runs signpost-update (core.luau registers it, fromWidgets).
updates.COMMAND = "Signpost: Update"

-- Key in omniwm.store: the update version a notice was shown for ("repair:" before it for a
-- repair, so a repair still shows after that version's update notice did).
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

-- Whether versions `a` and `b` are the same ("v" or not). An unreadable one is the same as none.
function updates.same(a: any, b: any): boolean
    local x, y = updates.parse(a), updates.parse(b)
    if not x or not y then return false end
    return x[1] == y[1] and x[2] == y[2] and x[3] == y[3]
end

-- The version to update to that the config half published, or nil. The config half publishes
-- it only when an update is due, and versions can start over (0.1.0 after 0.8.0), so any
-- well-formed version counts, not only a higher one. This same version means a repair: an
-- install that broke off, which the update finishes.
function updates.available(vars: any): string?
    local v = vars and vars["signpost.updateAvailable"]
    if updates.parse(v) then return v end
    return nil
end

-- Whether an available version (updates.available) is a repair of this one.
function updates.isRepair(latest: string): boolean
    return updates.same(latest, VERSION)
end

function updates.updateNotice(latest: string): message.Notice
    if updates.isRepair(latest) then
        return (message.check({
            title = "Signpost needs a repair",
            text = "The last install broke off · click, then Signpost: Update",
            symbol = "wrench.and.screwdriver", accent = "amber", seconds = 15, command = updates.COMMAND,
        })) :: message.Notice
    end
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
    if latest and updates.isRepair(latest) then
        return { text = "Repair", symbol = "wrench.and.screwdriver", accent = "amber",
            help = "The last install broke off. Click, then choose Signpost: Update", command = updates.COMMAND }
    end
    if latest then
        return { text = latest .. " is out", symbol = "arrow.down.circle", accent = "blue",
            help = "You have " .. VERSION .. ". Click, then choose Signpost: Update", command = updates.COMMAND }
    end
    return nil
end

-- `deps` = { omniwm }. `present(ctx, notice, opts)` shows a notice on that display if it is for
-- it (noticelayer.present) and says whether it did. These notices are polite: they wait while
-- another notice is up, and one that a later notice replaces counts as not shown.
function updates.checker(deps, present)
    local omniwm = deps.omniwm
    local s = {
        logged = nil, -- the config version a mismatch was logged for
        mismatch = nil, -- the config version a mismatch notice was shown for
        announced = nil, -- the update version already looked at this session
        pending = {}, -- notices waiting for their timer, by kind and display
    }
    local checker = {}

    -- Not from inside render: a moment later, on this render's display, if its island can be seen
    -- (a fullscreen app may hide it) and the notice is for it. Each display arms its own timer
    -- and touches only its own ctx: OmniShell lets an instance read no other display's data. A
    -- gone display's timer never comes back, so nothing is kept for it. `due()` is asked again
    -- when the timer fires (another display may have shown it meanwhile); `done(shown)` then,
    -- and `undo()` if a later notice replaces it before anyone saw it out.
    local function later(ctx, kind: string, notice, due: () -> boolean, done: (boolean) -> (), undo: () -> ())
        local island = ctx.data.island
        if not island then return end
        local key = kind .. "@" .. context.displayKey(ctx)
        if s.pending[key] then return end
        s.pending[key] = true
        local timer = omniwm.after(1, function()
            s.pending[key] = nil
            if not due() then return end
            local now = ctx.data and ctx.data.island
            done(now ~= nil and now.visible ~= false
                and present(ctx, notice, { polite = true, onReplaced = undo }))
        end)
        if not timer then s.pending[key] = nil end
    end

    -- Called on every render: remembers the display, shows a notice once for an update and
    -- for a version mismatch, and returns the sheet's tag (or nil).
    function checker.render(ctx): any
        local vars = ctx.data.vars or {}

        local latest = updates.available(vars)
        local mark = if latest and updates.isRepair(latest) then "repair:" .. latest else latest
        if latest and s.announced ~= mark then
            if omniwm.store.get(NOTIFIED) == mark then
                s.announced = mark
            else
                local before = omniwm.store.get(NOTIFIED)
                later(ctx, "update", updates.updateNotice(latest), function() return s.announced ~= mark end, function(shown)
                    if shown then
                        s.announced = mark
                        omniwm.store.set(NOTIFIED, mark)
                    end
                end, function()
                    if s.announced == mark then s.announced = nil end
                    if omniwm.store.get(NOTIFIED) == mark then omniwm.store.set(NOTIFIED, before) end
                end)
            end
        end

        local configVersion = vars["signpost.configVersion"]
        if type(configVersion) ~= "string" or configVersion == "" then configVersion = nil end
        if configVersion and configVersion ~= VERSION and s.mismatch ~= configVersion then
            if s.logged ~= configVersion then
                s.logged = configVersion
                omniwm.log("signpost: config " .. configVersion .. " and widget " .. VERSION
                    .. " differ; run install.sh again")
            end
            local version = configVersion
            later(ctx, "mismatch", updates.mismatchNotice(version), function() return s.mismatch ~= version end, function(shown)
                if shown then s.mismatch = version end
            end, function()
                if s.mismatch == version then s.mismatch = nil end
            end)
        end
        return updates.tag(configVersion, latest)
    end

    return checker
end

return updates
