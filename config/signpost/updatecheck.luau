--!nonstrict
-- The update check, on the config side: once a day `signpost-update --check` asks the origin of
-- the checkout Signpost was installed from for its newest release (a vX.Y.Z tag; never a
-- prompt), and a release it says is due goes to the widgets in the shell var
-- signpost.updateAvailable: the island shows a notice, the signpost-update bar widget a button.
-- Shell var signpost.install says what the check found of this install: "broken X" when an
-- install of this version X broke off (due as the same version: the update finishes it),
-- "complete X" when it is whole, unset while that isn't known.
-- signpost-update decides what is due (a newer release, any release when the installed
-- version is none, as after versions restarted at 0.1.0, or this same version when an install
-- broke off and needs finishing): this side only passes it on.
-- The last answer is kept, so a reload publishes it again without asking, but only while this
-- half is still the version that asked: after an install it's dropped and asked again. A repair
-- (the same version due) isn't kept: the repair reloads the config without changing the
-- version, so after a reload it is asked again a minute later. Tested by
-- tests/updatecheck.test.luau.

local updatecheck = {}

updatecheck.DAY = 24 * 60 * 60
updatecheck.HOUR = 60 * 60
updatecheck.STARTUP = 60 -- quiet for a minute after the config loads
updatecheck.VAR = "signpost.updateAvailable"
updatecheck.INSTALL = "signpost.install"
-- { at = Unix seconds, latest = release due or nil, installed = this half's version } after an
-- answer (with repair = true and no latest after a repair was due); { failedAt, failures,
-- installed } after none.
local KEY = "signpost.updateCheck"

-- signpost-update with `flag`: from the folder install.sh recorded (line 3 of .signpost-source),
-- else ~/.local/bin, else PATH.
function updatecheck.argv(flag: string): { string }
    return { "/bin/sh", "-c",
        'r="${OMNIWM_CONFIG_DIR:-$HOME/.config/omniwm}/.signpost-source"; '
            .. 'b=$(sed -n 3p "$r" 2>/dev/null); p="$b/signpost-update"; '
            .. '[ -n "$b" ] && [ -x "$p" ] || p="$HOME/.local/bin/signpost-update"; '
            .. '[ -x "$p" ] || p=signpost-update; exec "$p" ' .. flag }
end
updatecheck.ARGV = updatecheck.argv("--check")

-- `signpost-update --check`'s answer: true and the release when one is due ("Signpost X is out
-- …"), true and nil when up to date, false when it isn't an answer.
function updatecheck.parse(stdout: string?): (boolean, string?)
    if type(stdout) ~= "string" then return false, nil end
    local due = string.match(stdout, "^Signpost ([0-9]+%.[0-9]+%.[0-9]+) is out")
    if due then return true, due end
    return string.match(stdout, "^Signpost [0-9]+%.[0-9]+%.[0-9]+ is up to date") ~= nil, nil
end

local function version(v: any): { number }?
    if type(v) ~= "string" then return nil end
    local a, b, c = string.match(v, "^([0-9]+)%.([0-9]+)%.([0-9]+)$")
    if not a then return nil end
    return { tonumber(a) :: number, tonumber(b) :: number, tonumber(c) :: number }
end

-- Whether version `a` is newer than `b`.
function updatecheck.newer(a: any, b: any): boolean
    local x, y = version(a), version(b)
    if not x or not y then return false end
    for i = 1, 3 do
        if x[i] ~= y[i] then return x[i] > y[i] end
    end
    return false
end

-- Starts the checks for this half's version `current`. `now` gives Unix seconds (os.time).
function updatecheck.start(wm: any, current: string, now: (() -> number)?)
    local clock = now or os.time
    local logged = false
    local pending = false -- a check is running

    -- The saved answer, if it was given to this version: one from before an install is stale.
    local function saved(): any
        local last = wm.store.get(KEY)
        if type(last) == "table" and last.installed == current then return last end
        return nil
    end

    -- `latest`: the release due, or nil; this same version means a repair. `whole`: known whole.
    local function publish(latest: any, whole: boolean)
        local repair = latest == current
        if repair then
            wm.dispatch("shell", "set", updatecheck.INSTALL, "broken " .. current)
        elseif whole then
            wm.dispatch("shell", "set", updatecheck.INSTALL, "complete " .. current)
        else
            wm.dispatch("shell", "unset", updatecheck.INSTALL)
        end
        if type(latest) == "string" and version(latest) and not repair then
            wm.dispatch("shell", "set", updatecheck.VAR, latest)
        else
            wm.dispatch("shell", "unset", updatecheck.VAR)
        end
    end

    -- The last answer, from a callback (dispatch works only there), as the other switches. A
    -- repair isn't kept (see above): unknown until the check a minute later.
    wm.timer({ afterSeconds = 1 }, function()
        local last = saved()
        local answered = last ~= nil and last.at ~= nil and not last.repair
        publish(last and last.latest or nil, answered and last.latest == nil)
    end)

    -- When the next check is due: a day after an answer; after no answer (offline, a checkout
    -- it can't check), 1, 2, 4 … hours, at most a day. A time ahead of the clock (it was set
    -- wrong) counts as long ago.
    local function due(last: any): boolean
        if type(last) ~= "table" or last.repair then return true end
        local now = clock()
        local at = tonumber(last.at) or tonumber(last.failedAt) or 0
        if at > now then return true end
        local wait = updatecheck.DAY
        if last.at == nil then
            local n = math.clamp(tonumber(last.failures) or 1, 1, 5)
            wait = math.min(updatecheck.HOUR * 2 ^ (n - 1), updatecheck.DAY)
        end
        -- The hourly tick may land a little early.
        return now - at >= wait - 60
    end

    local function check()
        local last = saved()
        if pending or not due(last) then return end
        pending = true
        wm.launch(updatecheck.ARGV, function(result: any)
            pending = false
            local ok, latest = false, nil
            if result.status == "exited" and result.code == 0 then ok, latest = updatecheck.parse(result.stdout) end
            if not ok then
                if not logged then
                    logged = true
                    local why = string.match(result.stderr or "", "[^\n]+") or result.error or result.status
                    wm.log("signpost: update check: " .. tostring(why))
                end
                local failures = if type(last) == "table" and last.at == nil then (tonumber(last.failures) or 0) + 1 else 1
                -- What was due before stays due.
                wm.store.set(KEY, { failedAt = clock(), failures = failures, installed = current,
                    latest = if type(last) == "table" then last.latest else nil })
                return
            end
            if latest == current then
                wm.store.set(KEY, { at = clock(), repair = true, installed = current })
            else
                wm.store.set(KEY, { at = clock(), latest = latest, installed = current })
            end
            publish(latest, latest == nil)
        end)
    end
    wm.timer({ afterSeconds = updatecheck.STARTUP }, check)
    wm.timer({ everySeconds = updatecheck.HOUR }, check)
end

-- With the check off: no requests, and no version left from before.
function updatecheck.off(wm: any)
    wm.dispatch("shell", "unset", updatecheck.VAR)
    wm.dispatch("shell", "unset", updatecheck.INSTALL)
end

return updatecheck
