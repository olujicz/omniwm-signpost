--!strict
-- Is someone at the Mac? Every CHECK seconds a small probe reads whether the screen is locked
-- and how long since the last key or pointer input (ioreg). A lock, a sleep or AWAY idle seconds
-- make the Mac "away"; the first input after that makes it "back", and the shell var VAR gets
-- "<unix time>:<seconds away>". The Pomodoro component (signpost-pomodoro) starts focus on it.
-- presence.step is pure (tests/presence.test.luau); presence.start wires it to OmniWM.

local presence = {}

presence.VAR = "signpost.pomodoro.present"
presence.CHECK = 10
presence.AWAY = 300 -- idle seconds that count as away
presence.ACTIVE = 15 -- input this recent counts as back

local PROBE = [[
locked=0
ioreg -n Root -d1 | grep -q '"CGSSessionScreenIsLocked"=Yes' && locked=1
idle=$(ioreg -c IOHIDSystem -d4 | awk '/HIDIdleTime/ {print int($NF/1000000000); exit}')
echo "$locked ${idle:-0}"
]]
presence.ARGV = table.freeze({ "/bin/sh", "-c", PROBE })

export type State = { away: boolean, since: number? }
export type Back = { at: number, away: number }

-- "1 42" -> locked, idle seconds; nil for anything else.
function presence.parse(out: any): (boolean?, number?)
    if type(out) ~= "string" then return nil, nil end
    local l, i = string.match(out, "^[ \t\r\n]*([01])[ \t]+([0-9]+)[ \t\r\n]*$")
    if not l then return nil, nil end
    return l == "1", tonumber(i)
end

-- The state after a probe, and a Back when this probe is the return.
function presence.step(state: State, locked: boolean, idle: number, now: number): (State, Back?)
    if locked or idle >= presence.AWAY then
        if state.away then return state, nil end
        return { away = true, since = now - (if locked then math.min(idle, presence.AWAY) else idle) }, nil
    end
    if state.away and idle < presence.ACTIVE then
        local left = state.since or now
        return { away = false }, { at = now, away = math.max(0, (now - idle) - left) }
    end
    return state, nil
end

-- A sleep (or wake without a sleep seen) makes the Mac away from then.
function presence.asleep(state: State, now: number): State
    if state.away then return state end
    return { away = true, since = now }
end

function presence.start(wm: any, now: (() -> number)?)
    local clock = now or os.time
    local state: State = { away = false }
    local pending = false
    local logged = false

    local function probe()
        if pending then return end
        pending = true
        wm.launch(presence.ARGV, function(result: any)
            pending = false
            local locked, idle = nil, nil
            if result.status == "exited" and result.code == 0 then locked, idle = presence.parse(result.stdout) end
            if locked == nil or idle == nil then
                if not logged then
                    logged = true
                    wm.log("signpost: presence probe: " .. tostring(result.error or result.stderr or result.status))
                end
                return
            end
            local back
            state, back = presence.step(state, locked :: boolean, idle :: number, clock())
            if back then
                wm.dispatch("shell", "set", presence.VAR, string.format("%d:%d", back.at, back.away))
            end
        end)
    end

    wm.on("system.sleep", function() state = presence.asleep(state, clock()) end)
    wm.on("system.wake", function()
        state = presence.asleep(state, clock())
        probe()
    end)
    wm.timer({ everySeconds = presence.CHECK }, probe)
end

return presence
