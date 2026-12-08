-- Run: tests/run.sh (or: luau tests/notice.test.luau)
local notices = require("../config/signpost/notice")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local function lookups(windows): any
    return {
        windows = windows,
        workspaces = { { name = "2", displayName = "Code" }, { name = "3" } },
        -- Cocoa global frames (y up), as OmniWM reports them: display 2 sits above display 1.
        monitors = {
            { id = "1", name = "PHL", frame = { x = 0, y = 0, width = 1920, height = 1080 } },
            { id = "2", name = "ANMITE", frame = { x = 1920, y = 1080, width = 1600, height = 900 } },
        },
        rules = {
            { bundleId = "com.apple.calculator", layout = "float" },
            { bundleId = "com.example.dialogs", layout = "float", titleRegex = "Preferences" },
        },
    }
end

local finder = { id = "w1", bundleId = "com.apple.finder", app = "Finder", workspace = "2", monitor = "2", -- live rows use the bare number
    frame = { x = 1923, y = 1083, width = 1594, height = 863 },
    floating = true, manualOverride = "force-float" }
local calc = { id = "w2", bundleId = "com.apple.calculator", app = "Calculator", workspace = "3", monitor = "display:1",
    floating = true }
local other = { id = "w3", bundleId = "com.example.x", app = "X", workspace = "3", floating = true }
local tiledA = { id = "t1", bundleId = "a", app = "A", workspace = "2", floating = false, column = 1 }
local tiledB = { id = "t2", bundleId = "b", app = "B", workspace = "2", floating = false, column = 2 }
local tiledC = { id = "t3", bundleId = "c", app = "C", workspace = "2", floating = false, column = 3 }
local pad = { id = "s1", bundleId = "s", app = "S", workspace = "2", floating = true, scratchpad = true, scratchpadSlot = 4 }
local dialog = { id = "w4", bundleId = "com.example.dialogs", app = "D", workspace = "3", floating = true }
local e = lookups({ finder, calc, other, tiledA, tiledB, tiledC, pad, dialog })

check("current display: none", notices.currentDisplay(e) == nil)
check("current display", notices.currentDisplay({ monitors = { { id = "1" }, { id = "2", current = true } } }) == "display:2")
local d = notices.describe(e, finder)
check("describe force-float", d == "you toggled it · Code", d)
d = notices.describe(e, finder, true)
check("describe own toggle: no reason, just where", d == "Code", d)
d = notices.describe(e, calc)
check("describe app rule", d == "app rule · 3", d)
d = notices.describe(e, dialog)
check("describe narrowed rule", d == "app rule (some windows) or OmniWM's guess · 3", d)
d = notices.describe(e, other)
check("describe guess", d == "OmniWM's guess · 3", d)
d = notices.describe(e, tiledB)
check("describe column", d == "column 2 of 3 · Code", d)
d = notices.describe(e, pad)
check("describe scratchpad", d == "scratchpad 4 · Code", d)

local j = notices.encode({ title = 'a"b\\c' })
check("encode escapes", j == '{"title":"a\\"b\\\\c"}', j)
j = notices.encode({ title = "line\nbreak\t" })
check("encode control chars", j == '{"title":"line\\nbreak\\t"}', j)
j = notices.encode({ title = "✅ ok" })
check("encode emoji", j == '{"title":"✅ ok"}', j)
j = notices.encode({ title = "a · b \u{85} 🤖" })
check("encode keeps UTF-8 bytes 0x80-0x9f", j == '{"title":"a · b \u{85} 🤖"}', j)
j = notices.encode({ seconds = 2.5, a = "x" })
check("encode sorted keys and numbers", j == '{"a":"x","seconds":2.5}', j)

check("noticeFor unknown id", notices.noticeFor(e, "nope") == nil)
check("noticeFor nil id", notices.noticeFor(e, nil) == nil)
j = notices.noticeFor(e, "w1")
check("noticeFor floating", j == '{"accent":"amber","bundle":"com.apple.finder","detail":"you toggled it · Code",'
    .. '"display":"display:2","symbol":"macwindow.on.rectangle","text":"Finder","title":"Floating",'
    .. '"windowH":863,"windowW":1594,"windowX":3,"windowY":34}', j)
j = notices.noticeFor(e, "t2")
check("noticeFor tiled without monitor", j == '{"accent":"blue","bundle":"b","detail":"column 2 of 3 · Code",'
    .. '"symbol":"rectangle.split.3x1","text":"B","title":"Tiled"}', j)

-- Your own float/tile toggle (Hyper+F, palette, CLI) sets a manual override, and toggling back
-- clears it: no notice for either. A change with no override before or after is the rules'.
local quiet = notices.noticeFor(e, "w1", true)
check("noticeFor own toggle: no 'you toggled it'", quiet ~= nil and string.find(quiet, "toggled", 1, true) == nil, quiet)
check("ownToggle: override set", notices.ownToggle(nil, "force-float") == true)
check("ownToggle: override cleared", notices.ownToggle("force-tile", nil) == true)
check("ownToggle: rule change", notices.ownToggle(nil, nil) == false)
check("manualOverride: row value", notices.manualOverride({ windows = { { id = "a", manualOverride = "force-float" } } }, "a") == "force-float")
check("manualOverride: none", notices.manualOverride({ windows = { { id = "a" } } }, "a") == nil)
check("manualOverride: unknown window", notices.manualOverride({ windows = {} }, "a") == nil)

-- Opened elsewhere: a new window on a workspace no display shows.
local function openEvent(visible3: boolean): any
    return {
        id = "n1", workspaceName = "3", workspaceId = "ws3",
        windows = { { id = "n1", bundleId = "com.tinyspeck.slackmacgap", app = "Slack", workspace = "3" } },
        workspaces = { { id = "ws2", name = "2", displayName = "Code", visible = true },
            { id = "ws3", name = "3", displayName = "Chat", visible = visible3 } },
        monitors = { { id = "1", current = true } },
    }
end
local keys = { hotkeys = { { id = "switchWorkspace.2", binding = "Hyper+3" } } }
local j2 = notices.openedElsewhere(openEvent(false), keys)
check("elsewhere: notice", j2 ~= nil)
check("elsewhere: names the workspace", j2 ~= nil and string.find(j2, '"title":"Opened on Chat"', 1, true) ~= nil, j2)
check("elsewhere: the app", j2 ~= nil and string.find(j2, '"text":"Slack"', 1, true) ~= nil, j2)
check("elsewhere: how to get there", j2 ~= nil and string.find(j2, '"detail":"✦ 3 to go there"', 1, true) ~= nil, j2)
check("elsewhere: on the display you're on", j2 ~= nil and string.find(j2, '"display":"display:1"', 1, true) ~= nil, j2)
check("elsewhere: no window position (it isn't on screen)", j2 ~= nil and string.find(j2, "windowX", 1, true) == nil)
check("elsewhere: visible workspace, no notice", notices.openedElsewhere(openEvent(true), keys) == nil)
local unknown = openEvent(false); unknown.workspaces[2].visible = nil
check("elsewhere: visibility unknown, no notice", notices.openedElsewhere(unknown, keys) == nil)
local noKey = notices.openedElsewhere(openEvent(false), { hotkeys = {} })
check("elsewhere: no switch key, no hint", noKey ~= nil and string.find(noKey, "detail", 1, true) == nil, noKey)
local pad = openEvent(false); pad.windows[1].scratchpad = true
check("elsewhere: scratchpad window, no notice", notices.openedElsewhere(pad, keys) == nil)
local unknown = openEvent(false); unknown.workspaceName = "9"; unknown.workspaceId = "ws9"
check("elsewhere: unknown workspace, no notice", notices.openedElsewhere(unknown, keys) == nil)

-- With the bring key: both keys in the short form; only the bring key without a switch key.
local both = notices.openedElsewhere(openEvent(false), keys, "Hyper+G")
check("elsewhere: go and bring keys", both ~= nil and string.find(both, '"detail":"✦ 3 go there · ✦ G bring here"', 1, true) ~= nil, both)
local onlyBring = notices.openedElsewhere(openEvent(false), { hotkeys = {} }, "Hyper+G")
check("elsewhere: bring key only", onlyBring ~= nil and string.find(onlyBring, '"detail":"✦ G to bring it here"', 1, true) ~= nil, onlyBring)


-- An empty display name falls back to the workspace's name.
local blank = { windows = { tiledA }, workspaces = { { name = "2", displayName = "" } } }
local said = notices.describe(blank, tiledA)
check("empty displayName: the name", said == "column 1 of 1 · 2", said)

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: notice")
