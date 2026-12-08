--!strict
-- How strict the break screen is. Every break skipped, cut short or put off is a strike
-- (session.judge); strikes add up, and each level takes a way out off the screen:
--   0  everything: +2/+5 min, Skip break, End break early, Pause
--   1  firm lines; +5 min is gone
--   2  +2 min and End break early are gone too
--   3  Skip break and Pause are gone: the break runs
-- A break kept to the end takes a strike off (a long break all of them). The `discipline`
-- option: "escalating" (default) as above, "strict" always level 3, "off" always level 0.
-- Pure, tested in tests/discipline.test.luau.

local discipline = {}

export type Mode = "escalating" | "strict" | "off"
export type Allows = { postpone5: boolean, postpone2: boolean, endEarly: boolean, skip: boolean, pause: boolean }

discipline.MODES = table.freeze({ "escalating", "strict", "off" })
discipline.MAX = 3

function discipline.mode(raw: any): Mode
    return if raw == "strict" then "strict" elseif raw == "off" then "off" else "escalating"
end

function discipline.level(strikes: number?, mode: Mode): number
    if mode == "off" then return 0 end
    if mode == "strict" then return discipline.MAX end
    return math.clamp(strikes or 0, 0, discipline.MAX)
end

function discipline.allows(level: number): Allows
    return {
        postpone5 = level < 1,
        postpone2 = level < 2,
        endEarly = level < 2,
        skip = level < 3,
        pause = level < 3,
    }
end

-- The line under the break's title that says what the strikes cost, or nil with none.
--   "1 break skipped · 3 min added to this one"
function discipline.note(strikes: number?, owedSeconds: number?): string?
    local n = strikes or 0
    if n <= 0 then return nil end
    local head = string.format("%d %s skipped", n, if n == 1 then "break" else "breaks")
    local owed = math.ceil((owedSeconds or 0) / 60)
    if owed > 0 then
        return string.format("%s · %d min added to this one", head, owed)
    end
    return head .. " · keep this one to earn trust back"
end

return discipline
