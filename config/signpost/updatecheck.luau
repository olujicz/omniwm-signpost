--!nonstrict
-- The update check, on the config side: once a day `signpost-update --check` asks the origin of
-- the checkout Signpost was installed from for its newest release (a vX.Y.Z tag; never a
-- prompt), and a release it says is due goes to the widget in the shell var
-- signpost.updateAvailable: the island shows a notice once, the cheat sheet a tag. The update
-- itself is `signpost-update` in a terminal.
-- signpost-update decides what is due (a newer release, or any release when the installed
-- version is none, as after versions restarted at 0.1.0): this side only passes it on.
-- The last answer is kept, so a reload publishes it again without asking, but only while this
-- half is still the version that asked: after an install it's dropped and asked again. After no
-- answer (offline, a checkout it can't check) it asks again at the next hourly tick.
-- Tested by tests/updatecheck.test.luau.

local updatecheck = {}

updatecheck.DAY = 24 * 60 * 60
updatecheck.HOUR = 60 * 60
updatecheck.STARTUP = 60 -- quiet for a minute after the config loads
updatecheck.VAR = "signpost.updateAvailable"
-- { at = Unix seconds, latest = release due or nil, installed = this half's version }.
local KEY = "signpost.updateCheck"

-- signpost-update --check: from the folder install.sh recorded (line 3 of .signpost-source),
-- else ~/.local/bin, else PATH.
updatecheck.ARGV = { "/bin/sh", "-c",
    'r="${OMNIWM_CONFIG_DIR:-$HOME/.config/omniwm}/.signpost-source"; '
        .. 'b=$(sed -n 3p "$r" 2>/dev/null); p="$b/signpost-update"; '
        .. '[ -n "$b" ] && [ -x "$p" ] || p="$HOME/.local/bin/signpost-update"; '
        .. '[ -x "$p" ] || p=signpost-update; exec "$p" --check' }

-- `signpost-update --check`'s answer: true and the release when one is due ("Signpost X is out
-- …"), true and nil when up to date, false when it isn't an answer.
function updatecheck.parse(stdout: string?): (boolean, string?)
    if type(stdout) ~= "string" then return false, nil end
    local due = string.match(stdout, "^Signpost ([0-9]+%.[0-9]+%.[0-9]+) is out")
    if due then return true, due end
    return string.match(stdout, "^Signpost [0-9]+%.[0-9]+%.[0-9]+ is up to date") ~= nil, nil
end

-- Starts the checks for this half's version `current`. `now` gives Unix seconds (os.time).
function updatecheck.start(wm: any, current: string, now: (() -> number)?)
    local clock = now or os.time
    local logged = false
    local pending = false -- a check is running

    -- The saved answer, if it was given to this version: one from before an install is stale.
    local function saved(): any
        local last = wm.store.get(KEY)
        if type(last) == "table" and last.installed == current and tonumber(last.at) then return last end
        return nil
    end

    local function publish(latest: string?)
        if latest and latest ~= current then
            wm.dispatch("shell", "set", updatecheck.VAR, latest)
        else
            wm.dispatch("shell", "unset", updatecheck.VAR)
        end
    end

    -- The last answer, from a callback (dispatch works only there), as the other switches.
    wm.timer({ afterSeconds = 1 }, function()
        local last = saved()
        publish(last and last.latest or nil)
    end)

    local function check()
        local last = saved()
        if pending then return end
        -- A day after an answer (the hourly tick may land a little early). A time ahead of the
        -- clock (it was set wrong) counts as long ago.
        if last then
            local age = clock() - last.at
            if age >= 0 and age < updatecheck.DAY - 60 then return end
        end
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
                return
            end
            wm.store.set(KEY, { at = clock(), latest = latest, installed = current })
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
