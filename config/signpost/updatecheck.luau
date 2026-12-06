--!nonstrict
-- The update check, on the config side: once a day `signpost-update --check` asks the checkout
-- Signpost was installed from whether its upstream has a newer version (a git fetch; no network
-- prompt, as init.luau starts it), and a newer version goes to the widgets in the shell var
-- signpost.updateAvailable: the island shows a notice, the signpost-update bar widget a button.
-- The last answer is kept, so a reload publishes it again without asking. Tested by
-- tests/updatecheck.test.luau.

local updatecheck = {}

updatecheck.DAY = 24 * 60 * 60
updatecheck.HOUR = 60 * 60
updatecheck.STARTUP = 60 -- quiet for a minute after the config loads
updatecheck.VAR = "signpost.updateAvailable"
local KEY = "signpost.updateCheck" -- { at = Unix seconds, latest = version }
updatecheck.ARGV = { "/bin/sh", "-c",
    'p="$HOME/.local/bin/signpost-update"; [ -x "$p" ] || p=signpost-update; exec "$p" --check' }

-- The upstream version in `signpost-update --check`'s answer, or nil.
function updatecheck.parse(stdout: string?): string?
    if type(stdout) ~= "string" then return nil end
    return string.match(stdout, "^Signpost ([0-9]+%.[0-9]+%.[0-9]+) is ")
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

    local function publish(latest: any)
        if updatecheck.newer(latest, current) then
            wm.dispatch("shell", "set", updatecheck.VAR, latest)
        else
            wm.dispatch("shell", "unset", updatecheck.VAR)
        end
    end

    -- The last answer, from a callback (dispatch works only there), as the other switches.
    wm.timer({ afterSeconds = 1 }, function()
        local saved = wm.store.get(KEY)
        publish(type(saved) == "table" and saved.latest or nil)
    end)

    local function check()
        local last = wm.store.get(KEY)
        local at = type(last) == "table" and tonumber(last.at) or 0
        if pending or clock() - (at :: number) < updatecheck.DAY then return end
        pending = true
        wm.launch(updatecheck.ARGV, function(result: any)
            pending = false
            local latest = if result.status == "exited" and result.code == 0
                then updatecheck.parse(result.stdout) else nil
            if not latest then
                -- Offline, a checkout it can't check: try again on the next hourly tick.
                if not logged then
                    logged = true
                    local why = string.match(result.stderr or "", "[^\n]+") or result.error or result.status
                    wm.log("signpost: update check: " .. tostring(why))
                end
                return
            end
            wm.store.set(KEY, { at = clock(), latest = latest })
            publish(latest)
        end)
    end
    wm.timer({ afterSeconds = updatecheck.STARTUP }, check)
    wm.timer({ everySeconds = updatecheck.HOUR }, check)
end

-- With the check off: no requests, and no version left from before.
function updatecheck.off(wm: any)
    wm.dispatch("shell", "unset", updatecheck.VAR)
end

return updatecheck
