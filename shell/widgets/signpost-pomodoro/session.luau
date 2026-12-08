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
    deadline: number?, -- running: Unix time it ends
    remaining: number?, -- paused: seconds left
    endedAt: number?, -- done: Unix time it ended
    round: number, -- focus sessions finished since the last long break
    serial: number, -- counts started phases; names the alert
}
export type Options = { focus: number, shortBreak: number, longBreak: number, rounds: number }

session.DEFAULTS = table.freeze({ focus = 25, shortBreak = 5, longBreak = 15, rounds = 4 })
-- A phase that ended longer ago than this (seconds) is done without an alert, e.g. after the Mac slept.
session.STALE = 600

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

-- A record from the store, checked; anything wrong gives a fresh one.
function session.load(raw: any, opts: Options): Record
    if type(raw) ~= "table" or not PHASES[raw.phase] or not whole(raw.length) or raw.length < 1
        or not whole(raw.round) or raw.round < 0 or not whole(raw.serial) or raw.serial < 0 then
        return session.new(opts)
    end
    local r: Record = { phase = raw.phase, status = "idle", length = raw.length, round = raw.round, serial = raw.serial }
    if raw.status == "running" and type(raw.deadline) == "number" and raw.deadline == raw.deadline then
        r.status, r.deadline = "running", raw.deadline
    elseif raw.status == "paused" and type(raw.remaining) == "number" and raw.remaining > 0 and raw.remaining <= raw.length then
        r.status, r.remaining = "paused", raw.remaining
    elseif raw.status == "done" and type(raw.endedAt) == "number" and raw.endedAt == raw.endedAt then
        r.status, r.endedAt = "done", raw.endedAt
    else
        r.length = session.length(r.phase, opts)
    end
    return r
end

-- Starts the current phase from its full length (idle or done), or the phase after a done one.
function session.start(r: Record, opts: Options, now: number): Record
    if r.status == "running" or r.status == "paused" then return r end
    local base = if r.status == "done" then session.advance(r, opts) else r
    local n = copy(base)
    n.status, n.length = "running", session.length(n.phase, opts)
    n.deadline, n.remaining, n.endedAt = now + n.length, nil, nil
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
    if n.phase == "focus" then n.round = r.round + 1 end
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
    n.status, n.length = "idle", session.length(n.phase, opts)
    n.deadline, n.remaining, n.endedAt = nil, nil, nil
    return n
end

function session.reset(r: Record, opts: Options): Record
    return session.new(opts, r.serial)
end

-- Seconds left: the full phase while idle, none when done.
function session.remaining(r: Record, opts: Options, now: number): number
    if r.status == "running" then return math.max(0, (r.deadline :: number) - now) end
    if r.status == "paused" then return r.remaining :: number end
    if r.status == "done" then return 0 end
    return session.length(r.phase, opts)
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

-- The component's activity: priority for roots that promote components, and an alert while a
-- phase has just ended (Signpost shows it as a notice once).
function session.activity(r: Record, opts: Options, now: number): any
    local priority = if r.status == "done" then 80 elseif r.status == "running" then 60 elseif r.status == "paused" then 20 else 0
    local out: any = { priority = priority, label = session.label(r, opts) }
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
