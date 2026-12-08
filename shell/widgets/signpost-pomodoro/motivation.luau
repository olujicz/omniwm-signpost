--!strict
-- Short lines shown on the break screen to make the break stick. Two tones: "gentle" invites,
-- "firm" pushes. The line follows the break (serial) and turns over every ROTATE seconds, so a
-- long break does not stare back with the same sentence. Pure, tested in tests/motivation.test.luau.

local motivation = {}

export type Tone = "gentle" | "firm"

motivation.TONES = table.freeze({ "gentle", "firm" })
motivation.DEFAULT = "gentle"
motivation.ROTATE = 60

local LINES = {
    gentle = {
        short = {
            "Rest your eyes — look at something far away.",
            "Look out the window. Let your eyes go soft.",
            "Roll your shoulders. Unclench your jaw.",
            "Breathe in for four, out for six.",
            "Blink slowly. Your eyes earned this.",
            "Stand up and shake out your hands.",
            "Rest is part of the work, not a pause from it.",
            "The work will still be there in a few minutes.",
            "Sit back. Nothing needs you right now.",
            "Notice three things you can hear.",
        },
        long = {
            "Stand up, stretch, and grab some water.",
            "Take a short walk. Ideas show up while moving.",
            "Get some daylight on your face.",
            "Step outside for a few breaths of fresh air.",
            "Eat something real. Your brain runs on it.",
            "Stretch your back, neck and wrists.",
            "You earned this one. Take all of it.",
            "Leave the desk. Let your mind wander.",
        },
    },
    firm = {
        short = {
            "Hands off the keyboard. Now.",
            "Eyes off the screen. Look away.",
            "No “one more thing.” Stand up.",
            "This is a break, not time to check chat.",
            "The task can wait. Your eyes can’t.",
            "Don’t start anything new. Just rest.",
            "You set this timer for a reason. Respect it.",
            "Skipped breaks cost you the next focus round.",
            "Phone down too. That’s still a screen.",
            "Get up. Refill your water. Go.",
        },
        long = {
            "Get up. Walk away from the desk.",
            "No screens. Not your phone either.",
            "Water. Stretch. Walk. In that order.",
            "Skipping breaks is how burnout starts.",
            "Resting isn’t lazy. It’s the job. Go.",
            "Your next good idea is on this walk.",
            "Out of the chair until the timer ends.",
            "You’ve worked hard. Now stop. Really stop.",
        },
    },
}

-- The option value as a tone, or the default.
function motivation.tone(raw: any): Tone
    return if raw == "firm" then "firm" else "gentle"
end

-- Every line for a tone and break kind ("short" or "long"); for tests and pickers.
function motivation.lines(tone: Tone, phase: string): { string }
    local set = (LINES :: any)[tone] or LINES.gentle
    return if phase == "long" then set.long else set.short
end

-- The line to show now: stable within a ROTATE window, different from break to break.
function motivation.pick(tone: Tone, phase: string, serial: number, now: number): string
    local list = motivation.lines(tone, phase)
    local step = math.floor(now / motivation.ROTATE)
    return list[(serial * 3 + step) % #list + 1]
end

return motivation
