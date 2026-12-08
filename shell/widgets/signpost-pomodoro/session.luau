--!strict
-- A Pomodoro session as a plain record: which phase (focus, short or long break), whether it is
-- idle, running, paused or done, and when it ends. Pure (the time is passed in), so
-- tests/pomodoro-session.test.luau can drive it; pomodoro.luau keeps it, saves it and draws it.
-- Functions return a new record and never change the one given.

local session = {}

export type Phase = "focus" | "short" | "long"
export type Status = "idle" | "running" | "paused" | "done"
export type Record = {
    phase: Phase,
    status: Status,
    length: number, -- seconds of the phase that runs, was paused or is done
    extra: number?, -- idle: extra seconds added with +1m/+5m on top of the phase option
    deadline: number?, -- running: Unix time it ends
    remaining: number?, -- paused: seconds left
    endedAt: number?, -- done: Unix time it ended
    round: number, -- focus sessions finished since the last long break
    serial: number, -- counts started phases; names the alert
    strikes: number?, -- breaks skipped, cut short or put off lately (session.judge); a full break takes one off
    owed: number?, -- seconds of skipped break time added to the next break
}
export type Options = { focus: number, shortBreak: number, longBreak: number, rounds: number }
export type Dots = { total: number, done: number, active: number? }

session.DEFAULTS = table.freeze({ focus = 25, shortBreak = 5, longBreak = 15, rounds = 4 })
-- A phase that ended longer ago than this (seconds) is done without an alert, e.g. after the Mac slept.
session.STALE = 600
-- Cap for quick +1m/+5m extensions so a phase never grows past 3 hours.
session.MAX_SECONDS = 180 * 60
-- Strikes count up to this; owed break time up to MAX_OWED seconds.
session.MAX_STRIKES = 5
session.MAX_OWED = 10 * 60

-- Two cadences, switched from the panel. Classic is the studied 25/5 (Biwer et al. 2023);
-- deep work gets longer blocks and breaks (longer breaks help with demanding tasks,
-- Albulescu et al. 2022), with a long break after about 100 minutes of focus.
session.CADENCES = table.freeze({
    classic = table.freeze({ focus = 25, shortBreak = 5, longBreak = 15, rounds = 4 }),
    deep = table.freeze({ focus = 50, shortBreak = 10, longBreak = 30, rounds = 2 }),
})

local LIMITS: { [string]: { number } } = { focus = { 1, 180 }, shortBreak = { 1, 60 }, longBreak = { 1, 120 }, rounds = { 1, 12 } }

local function whole(v: any): boolean
    return type(v) == "number" and v == v and v % 1 == 0 and v > -math.huge and v < math.huge
end

-- The component's options (component.manifest.luau), each a whole number in range or its default.
function session.options(raw: any): Options
    local out: any = {}
    for name, range in LIMITS do
        local v = if type(raw) == "table" then raw[name] else nil
        out[name] = if whole(v) and v >= range[1] and v <= range[2] then v else (session.DEFAULTS :: any)[name]
    end
    return out
end

function session.length(phase: Phase, opts: Options): number
    local minutes = if phase == "focus" then opts.focus elseif phase == "short" then opts.shortBreak else opts.longBreak
    return minutes * 60
end

function session.new(opts: Options, serial: number?): Record
    return { phase = "focus", status = "idle", length = session.length("focus", opts), round = 0, serial = serial or 0 }
end

local function copy(r: Record): Record
    return table.clone(r) :: any
end

local PHASES = { focus = true, short = true, long = true }

local function isBreak(phase: string): boolean
    return phase == "short" or phase == "long"
end

-- Owed seconds a break of `r` gets on top of its length (none for focus).
local function owedFor(r: Record): number
    return if isBreak(r.phase) and type(r.owed) == "number" and r.owed > 0 then r.owed else 0
end

-- Seconds an idle phase of `r` runs: its option, plus extra from +1m/+5m and owed break time.
local function fullLength(r: Record, opts: Options): number
    return math.min(session.MAX_SECONDS, session.length(r.phase, opts) + (r.extra or 0) + owedFor(r))
end

-- A record from the store, checked; anything wrong gives a fresh one.
function session.load(raw: any, opts: Options): Record
    if type(raw) ~= "table" or not PHASES[raw.phase] or not whole(raw.length) or raw.length < 1
        or not whole(raw.round) or raw.round < 0 or not whole(raw.serial) or raw.serial < 0 then
        return session.new(opts)
    end
    local r: Record = { phase = raw.phase, status = "idle", length = raw.length, round = raw.round, serial = raw.serial }
    if whole(raw.strikes) and raw.strikes > 0 then r.strikes = math.min(raw.strikes, session.MAX_STRIKES) end
    if whole(raw.owed) and raw.owed > 0 then r.owed = math.min(raw.owed, session.MAX_OWED) end
    if raw.status == "running" and type(raw.deadline) == "number" and raw.deadline == raw.deadline then
        r.status, r.deadline = "running", raw.deadline
    elseif raw.status == "paused" and type(raw.remaining) == "number" and raw.remaining > 0 and raw.remaining <= raw.length then
        r.status, r.remaining = "paused", raw.remaining
    elseif raw.status == "done" and type(raw.endedAt) == "number" and raw.endedAt == raw.endedAt then
        r.status, r.endedAt = "done", raw.endedAt
    else
        r.length = session.length(r.phase, opts)
        if whole(raw.extra) and raw.extra > 0 then
            local extra = math.min(raw.extra, math.max(0, session.MAX_SECONDS - r.length))
            if extra > 0 then
                r.extra = extra
                r.length += extra
            end
        end
        r.length = fullLength(r, opts)
    end
    return r
end

-- Starts the current phase from its full length (idle or done), or the phase after a done one.
function session.start(r: Record, opts: Options, now: number): Record
    if r.status == "running" or r.status == "paused" then return r end
    local base = if r.status == "done" then session.advance(r, opts) else r
    local n = copy(base)
    if base.status ~= "idle" then n.extra = nil end
    n.status = "running"
    n.length = fullLength(n, opts)
    -- A break that starts takes the owed time in; cutting it short owes it again (session.judge).
    if isBreak(n.phase) then n.owed = nil end
    n.extra, n.deadline, n.remaining, n.endedAt = nil, now + n.length, nil, nil
    n.serial = r.serial % 2147483647 + 1
    return n
end

function session.pause(r: Record, now: number): Record
    if r.status ~= "running" then return r end
    local left = (r.deadline :: number) - now
    if left <= 0 then return session.tick(r, now) end
    local n = copy(r)
    n.status, n.remaining, n.deadline = "paused", left, nil
    return n
end

function session.resume(r: Record, now: number): Record
    if r.status ~= "paused" then return r end
    local n = copy(r)
    n.status, n.deadline, n.remaining = "running", now + (r.remaining :: number), nil
    return n
end

-- The one main button: start, pause or resume.
function session.toggle(r: Record, opts: Options, now: number): Record
    if r.status == "running" then return session.pause(r, now) end
    if r.status == "paused" then return session.resume(r, now) end
    return session.start(r, opts, now)
end

-- A running phase whose time is up becomes done (ended at its deadline); else `r` as it is.
function session.tick(r: Record, now: number): Record
    if r.status ~= "running" or now < (r.deadline :: number) then return r end
    local n = copy(r)
    n.status, n.endedAt, n.deadline = "done", r.deadline, nil
    if n.phase == "focus" then
        n.round = r.round + 1
    elseif (r.strikes or 0) > 0 then
        -- A break kept to the end earns trust back: a short one takes off a strike, a long one all.
        local left = if r.phase == "long" then 0 else (r.strikes :: number) - 1
        n.strikes = if left > 0 then left else nil
    end
    return n
end

-- The next phase, idle: after focus a break (long every `rounds` focus sessions), after a break focus.
-- A focus session skipped before it is done doesn't count.
function session.advance(r: Record, opts: Options): Record
    local n = copy(r)
    if r.phase == "focus" then
        n.phase = if r.round > 0 and r.round % opts.rounds == 0 then "long" else "short"
    else
        n.phase = "focus"
        if r.phase == "long" then n.round = 0 end
    end
    n.extra, n.deadline, n.remaining, n.endedAt = nil, nil, nil, nil
    n.status, n.length = "idle", fullLength(n, opts)
    return n
end

-- Jumps directly to `phase` (idle, full length); tapping the already-active phase is a no-op so
-- an accidental click can't cancel a running timer.
function session.setPhase(r: Record, phase: Phase, opts: Options): Record
    if not PHASES[phase] or r.phase == phase then return r end
    local n = copy(r)
    n.extra, n.deadline, n.remaining, n.endedAt = nil, nil, nil, nil
    n.phase, n.status = phase, "idle"
    n.length = fullLength(n, opts)
    return n
end

-- Adds `seconds` to the current phase (capped at MAX_SECONDS left). When done, re-opens the phase
-- for that extra time and undoes a focus round increment so finishing doesn't count it twice.
function session.extend(r: Record, seconds: number, opts: Options, now: number): Record
    if type(seconds) ~= "number" or seconds ~= seconds or seconds <= 0 then return r end
    local cur = session.tick(r, now)
    local left = session.remaining(cur, opts, now)
    local add = math.min(seconds, math.max(0, session.MAX_SECONDS - left))
    if add <= 0 then return cur end
    local n = copy(cur)
    if cur.status == "running" then
        n.deadline = (cur.deadline :: number) + add
        n.length = cur.length + add
    elseif cur.status == "paused" then
        n.remaining = (cur.remaining :: number) + add
        n.length = cur.length + add
    elseif cur.status == "done" then
        n.status = "running"
        n.deadline = now + add
        n.length = cur.length + add
        n.endedAt = nil
        if cur.phase == "focus" then n.round = math.max(0, cur.round - 1) end
        n.serial = cur.serial % 2147483647 + 1
    else
        n.extra = (cur.extra or 0) + add
        n.length = fullLength(n, opts)
    end
    return n
end

-- Back to idle focus; strikes and owed break time stay (starting over doesn't clear them).
function session.reset(r: Record, opts: Options): Record
    local n = session.new(opts, r.serial)
    n.strikes, n.owed = r.strikes, r.owed
    return n
end

-- `after` (what an action made of `before`), with a strike when the action broke a break:
-- ending a break before its time or leaving it for focus owes the time left; skipping a break
-- that is due owes all of it; putting a due break off (+2m/+5m on focus) owes nothing but still
-- counts. Ending a break that is already over, or skipping focus, is fine.
function session.judge(before: Record, after: Record, opts: Options, now: number): Record
    if after == before then return after end
    local owe: number? = nil
    if isBreak(before.phase) and before.status ~= "done" and after.phase == "focus" then
        owe = session.remaining(before, opts, now) - owedFor(before)
    elseif before.phase == "focus" and before.status == "done" and after.phase == "focus" then
        owe = if after.status == "running" then 0 else session.length(session.advance(before, opts).phase, opts)
    end
    if owe == nil then return after end
    local n = copy(after)
    n.strikes = math.min(session.MAX_STRIKES, (before.strikes or 0) + 1)
    local owed = math.min(session.MAX_OWED, (before.owed or 0) + math.ceil(owe))
    n.owed = if owed > 0 then owed else nil
    return n
end

-- Seconds left: the full phase (plus any idle extension) while idle, none when done.
function session.remaining(r: Record, opts: Options, now: number): number
    if r.status == "running" then return math.max(0, (r.deadline :: number) - now) end
    if r.status == "paused" then return r.remaining :: number end
    if r.status == "done" then return 0 end
    return fullLength(r, opts)
end

-- Remaining fraction of the current phase (0–1): 1 while idle, draining while running/paused, 0 done.
function session.fraction(r: Record, opts: Options, now: number): number
    if r.status == "done" then return 0 end
    if r.status == "idle" then return 1 end
    if r.length <= 0 then return 0 end
    return math.clamp(session.remaining(r, opts, now) / r.length, 0, 1)
end

-- Round indicator dots for the cycle toward a long break: how many are done, and which focus dot
-- (1-based) is currently up, if any.
function session.dots(r: Record, opts: Options): Dots
    local total = opts.rounds
    local fullCycle = r.phase == "long"
        or (r.phase == "focus" and r.status == "done" and r.round > 0 and r.round % total == 0)
    if fullCycle then
        return { total = total, done = total, active = nil }
    end
    local done = r.round % total
    local active = if r.phase == "focus" and r.status ~= "done" then done + 1 else nil
    return { total = total, done = done, active = active }
end

-- "25:00", "4:05"; seconds rounded up, so 0:00 shows only at the end.
function session.format(seconds: number): string
    local s = math.max(0, math.ceil(seconds))
    return string.format("%d:%02d", s // 60, s % 60)
end

-- What the expanded view says above the time: "Focus · 2 of 4", "Short break", "Focus done".
function session.label(r: Record, opts: Options): string
    if r.status == "done" then
        return if r.phase == "focus" then "Focus done" else "Break over"
    end
    if r.phase == "focus" then
        return string.format("Focus · %d of %d", r.round % opts.rounds + 1, opts.rounds)
    end
    return if r.phase == "short" then "Short break" else "Long break"
end

-- What the button after a done phase says.
function session.nextLabel(r: Record, opts: Options): string
    local n = session.advance(r, opts)
    return if n.phase == "focus" then "Start focus" elseif n.phase == "short" then "Start break" else "Start long break"
end

-- Skips straight to idle focus (e.g. "Skip break" from focus-done, or "End break early").
function session.skipToFocus(r: Record, opts: Options): Record
    local n = if r.phase == "focus" then session.advance(r, opts) else r
    return session.advance(n, opts)
end

-- Whether the full-screen break takeover should cover the display at `now`:
-- when a recent focus/break phase just finished, or while a break is actively running/paused.
function session.showsOverlay(r: Record, now: number): boolean
    if r.status == "done" then
        return r.endedAt ~= nil and now - (r.endedAt :: number) < session.STALE
    end
    if (r.phase == "short" or r.phase == "long") and (r.status == "running" or r.status == "paused") then
        return true
    end
    return false
end

-- The component's activity: priority for roots that promote components, `views = { "overlay" }`
-- while the full-screen break screen should show, and an alert while a phase has just ended
-- (for roots without full-screen overlay support).
function session.activity(r: Record, opts: Options, now: number): any
    local priority = if r.status == "done" then 80 elseif r.status == "running" then 60 elseif r.status == "paused" then 20 else 0
    local out: any = { priority = priority, label = session.label(r, opts) }
    if session.showsOverlay(r, now) then
        out.views = { "overlay" }
    end
    if r.status == "done" and now - (r.endedAt :: number) < session.STALE then
        local focus = r.phase == "focus"
        out.alert = {
            id = tostring(r.serial),
            title = if focus then "Focus done" else "Break over",
            text = if focus then session.nextLabel(r, opts) .. " when you're ready" else "Start focus when you're ready",
            symbol = if focus then "cup.and.saucer.fill" else "timer",
            accent = if focus then "green" else "red",
            seconds = 8,
        }
    end
    return out
end

return session
