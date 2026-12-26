-- Run: tests/run.sh (or: luau tests/root.test.luau)
-- The whole widget (root.luau, which init.luau hands OmniShell's globals) against fake globals:
-- triggers, the column map and the cheat sheet.
local fake = require("./fakeshell")
local makeRoot = require("../shell/widgets/signpost/root")
local cheatsheet = require("../config/signpost/cheatsheet")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local omniwm
local root
local function fresh()
    omniwm = fake.omniwm()
    root = makeRoot({ ui = fake.ui, omniwm = omniwm, json = fake.json })
end

-- A display showing workspace `active` ("1" is focused) with a bar listing it, or none.
local function context(active: string, withBar: boolean?): any
    return {
        state = {},
        data = {
            vars = {},
            workspaces = { { id = "1", focused = true }, { id = "2" } },
            bar = if withBar == false then nil else { monitorId = "display:1", workspaces = { { id = active } } },
            island = { display = "PHL", size = { w = 1920, h = 1080 }, menuBar = 24, visible = true,
                usableRect = { x = 0, y = 24, w = 1920, h = 990 },
                navigation = { workspace = active, layout = "niri", focused = "a", windows = {} } },
        },
    }
end

local function key(tree: any, k: string): any
    return fake.find(tree, function(n) return n.key == k end)
end

-- No island: an empty box.
fresh()
local bare = { state = {}, data = { vars = {} } }
check("no island: empty box", (root.render(bare) :: any).kind == "box")

-- The column map: shows on the focused display when the focused column changes, even though
-- the island holds no keyboard focus (island.focused is false then).
fresh()
local c = context("1")
c.data.island.focused = false
local nav = c.data.island.navigation
nav.windows = { { id = "a", column = 1 }, { id = "b", column = 2 }, { id = "c", column = 3 } }
check("map: not for the first snapshot", key(root.render(c), "columnMap") == nil)
nav.focused = "b"
check("map: shows when the column changes", key(root.render(c), "columnMap") ~= nil)
local pill = key(root.render(c), "pill")
check("map: pill at the bottom, above the Dock", pill ~= nil and pill.align == "bottom" and pill.dy == (24 + 990) - 1080 - 18
    and pill.appear.dy > 0, pill and pill.dy)
omniwm.fire()
check("map: hides when its timer fires", key(root.render(c), "columnMap") == nil)
local other = context("2")
other.data.island.navigation.windows = nav.windows
root.render(other)
other.data.island.navigation.focused = "c"
check("map: not on a display without the focused workspace", key(root.render(other), "columnMap") == nil)
c.data.vars["signpost.columnMap"] = "off"
nav.focused = "c"
check("map: off by the shell var", key(root.render(c), "columnMap") == nil)
c.data.vars["signpost.columnMap"] = nil
omniwm.refuseTimers = true
nav.focused = "a"
check("map: no timer, not shown", key(root.render(c), "columnMap") == nil)

-- An even number of columns makes the map an odd width; the lit segment takes the extra pixel, so
-- the centered map still starts on a whole pixel.
for _, case in { { 1, "glass", 60 }, { 2, "glass", 59 }, { 1, "solid", 60 }, { 2, "solid", 59 } } do
    fresh()
    local two = context("1")
    two.data.bar.scale = case[1]
    two.select = function(k1: string, k2: string) local t = two.data[k1]; return t and t[k2] end
    root.trigger(two, { name = "style", value = case[2] })
    local n = two.data.island.navigation
    n.windows = { { id = "a", column = 1 }, { id = "b", column = 2 } }
    root.render(two)
    n.focused = "b"
    local segments = key(root.render(two), "segments")
    local w = 18 + segments.gap + segments[1].w + segments[2].w
    check("map: whole pixels, " .. case[2] .. " at " .. case[1] .. "x", w == case[3], w)
end

-- The style trigger: saved, and read from the store only once.
fresh()
c = context("1")
root.trigger(c, { name = "style", value = "nope" })
check("style: unknown logged", #omniwm.logs == 1 and c.state.style == nil, omniwm.logs[1])
root.trigger(c, { name = "style", value = "solid" })
check("style: saved", omniwm.stored.style == "solid")
local reads = 0
omniwm.store.get = function(k: string) if k == "style" then reads += 1 end; return omniwm.stored[k] end
local c2 = context("1")
root.render(c2); root.render(c2); root.render(c2)
check("style: read from the store once", reads == 1, reads)

-- Mode trigger: the first word.
root.trigger(c, { name = "mode", value = "resize display:2" })
check("mode: first word", c.state.mode == "resize")

-- The cheat sheet: opens on the focused display, runs what Return marks.
fresh()
local settings = { general = { hyperKeyModifiers = "Control+Option+Command" }, hotkeys = {
    { id = "focusMonitorNext", binding = "Hyper+Period" },
    { id = "focusMonitorPrevious", binding = "Hyper+Comma" },
    { id = "switchWorkspace.0", binding = "Hyper+1" },
    { id = "switchWorkspace.1", binding = "Hyper+2" },
    { id = "switchWorkspace.2", binding = "Hyper+3" },
    { id = "toggleFocusedWindowFloating", binding = "Hyper+F" },
    { id = "toggleFloatingFocus", binding = "Hyper+Shift+F" },
} }
local payload = cheatsheet.payload(settings, { sheetHotkey = "Hyper+Slash" })
local function withSheet(ctx)
    for i, chunk in cheatsheet.chunks(payload, 4000) do
        ctx.data.vars["signpost.sheet." .. i] = chunk
        ctx.data.vars["signpost.sheet.count"] = tostring(i)
    end
    ctx.data.vars["signpost.sheet.version"] = cheatsheet.version(payload)
    return ctx
end
c = withSheet(context("1"))
local away = withSheet(context("2"))
root.trigger(c, { name = "sheet", value = "toggle" })
root.trigger(away, { name = "sheet", value = "toggle" })
check("sheet: opens on the focused display", c.state.sheet == true and away.state.sheet ~= true)
local tree = root.render(c)
local input = fake.find(tree, function(n) return n.kind == "input" end)
check("sheet: search field", input ~= nil and input.onChange ~= nil)
-- A Shift variant's line is keyed e<n>s (sheet/view.luau, entryLines).
local shiftRow = fake.find(tree, function(n) return type(n.key) == "string" and string.match(n.key, "^e%d+s$") ~= nil and key(n, "action") ~= nil end)
check("sheet: active Shift variant uses primary text color", shiftRow ~= nil and key(shiftRow, "action").color == "foreground",
    shiftRow and key(shiftRow, "action").color)
-- Each line's action text is capped to the room its card leaves beside the keys, so a long one
-- can't run into the next column (at 1512 pt, "Send window to monitor left/down/up/right" did).
local function actionsFit(t: any): (boolean, string?)
    local ok, why, seen = true, nil, 0
    fake.walk(t, function(n)
        if type(n.key) ~= "string" or string.sub(n.key, 1, 4) ~= "card" then return end
        local inner = n.w - 2 * n.pad
        fake.walk(n, function(a)
            if a.key == "action" then seen += 1 end
            if a.key == "action" and (type(a.maxWidth) ~= "number" or a.maxWidth > inner - 20) then
                ok, why = false, a.text .. " " .. tostring(a.maxWidth) .. " in " .. inner
            end
        end)
    end)
    if seen == 0 then return false, "no action lines" end
    return ok, why
end
check("sheet: action text capped to its card", actionsFit(tree))
c.data.island.size = { w = 1512, h = 982 }
check("sheet: action text capped on a 1512 pt display", actionsFit(root.render(c)))
-- Workspace rows: a long label and display tag are capped too, inside the card's padding.
do
    local wsPayload = cheatsheet.payload({ general = settings.general, hotkeys = settings.hotkeys, workspaces = {
        { name = "1", displayName = string.rep("A very long workspace name ", 4),
            monitorAssignment = { type = "specificDisplay", output = { name = "A display with a long name" } } },
    }, appRules = { { bundleId = "com.example.editor", assignToWorkspace = "1" } } },
        { sheetHotkey = "Hyper+Slash" })
    local wc = context("1")
    for i, chunk in cheatsheet.chunks(wsPayload, 4000) do
        wc.data.vars["signpost.sheet." .. i] = chunk
        wc.data.vars["signpost.sheet.count"] = tostring(i)
    end
    wc.data.vars["signpost.sheet.version"] = cheatsheet.version(wsPayload)
    wc.data.island.size = { w = 1512, h = 982 }
    root.trigger(wc, { name = "sheet", value = "open" })
    local wsCard = key(root.render(wc), "card-workspaces")
    local wsLabel, wsDisplay = wsCard and key(wsCard, "label"), wsCard and key(wsCard, "display")
    check("sheet: workspace label and display capped to the card", wsLabel ~= nil and wsDisplay ~= nil
        and type(wsLabel.maxWidth) == "number" and type(wsDisplay.maxWidth) == "number"
        and wsLabel.maxWidth + wsDisplay.maxWidth < wsCard.w - 2 * wsCard.pad, wsLabel and wsLabel.maxWidth)
end
-- In window mode the Window mode card goes first, marked "On now"; not in another mode.
do
    local function modeSheet(): any
        local modePayload = cheatsheet.payload({ general = settings.general, hotkeys = {
            { id = "toggleWindowMode", binding = "Hyper+Semicolon" },
            { id = "cycleSizeForward", binding = "Unassigned", modeKey = "R" },
        } }, { sheetHotkey = "Hyper+Slash" })
        local mc = context("1")
        for i, chunk in cheatsheet.chunks(modePayload, 4000) do
            mc.data.vars["signpost.sheet." .. i] = chunk
            mc.data.vars["signpost.sheet.count"] = tostring(i)
        end
        mc.data.vars["signpost.sheet.version"] = cheatsheet.version(modePayload)
        root.trigger(mc, { name = "sheet", value = "open" })
        return mc
    end
    local function onNow(mc: any): string?
        local first = key(key(root.render(mc), "col1"), "text")
        return if key(root.render(mc), "on") ~= nil and first then first.text else nil
    end
    local mc = modeSheet()
    root.trigger(mc, { name = "mode", value = "window" })
    check("mode: window mode card first", onNow(mc) == "Window mode", onNow(mc))
    root.trigger(mc, { name = "mode", value = "paused" })
    check("mode: none for another mode", onNow(mc) == nil, onNow(mc))
end
c.data.island.size = { w = 1920, h = 1080 }
check("sheet: no Esc pill (Escape and the clear button do it)", key(tree, "esc") == nil)

-- The row Return runs is marked and clickable, with Return's command: a pair line too.
local function marked(t: any): any
    return fake.find(t, function(n)
        return n.onClick ~= nil and fake.find(n, function(s) return s.kind == "symbol" and s.name == "return" end) ~= nil
    end)
end
input.onChange(c, { text = "monitor" })
tree = root.render(c)
local row = marked(tree)
check("pair: Return's row is marked", c.state.returnCommand ~= nil and row ~= nil and row.help == c.state.returnCommand,
    c.state.returnCommand)
-- A series row runs the key the query names.
input.onChange(c, { text = "hyper 2" })
tree = root.render(c)
row = marked(tree)
check("series: hyper 2 goes to workspace 2", c.state.returnCommand == "switch-workspace 2" and row ~= nil,
    c.state.returnCommand)
-- Return (a typed newline) runs it and closes the sheet: the match for the query as typed, even
-- when Return comes before the render that marks it.
input = fake.find(tree, function(n) return n.kind == "input" end)
input.onChange(c, { text = "hyper 3" })
input.onChange(c, { text = "hyper 3\n" })
check("return: runs and closes", omniwm.ran[1] == "switch-workspace 3" and c.state.sheet == false, omniwm.ran[1])
-- Nothing to search for: nothing marked, Return does nothing.
root.trigger(c, { name = "sheet", value = "open" })
input = fake.find(root.render(c), function(n) return n.kind == "input" end)
input.onChange(c, { text = "   " })
tree = root.render(c)
check("blank query: nothing marked", c.state.returnCommand == nil and marked(tree) == nil)
-- Esc clears, then closes.
input.onCancel(c)
check("esc: clears", c.state.query == "" and c.state.sheet == true)
input.onCancel(c)
check("esc twice: closes", c.state.sheet == false)
-- Solid style: Return row hover keeps an accent tint instead of swapping to neutral gray.
root.trigger(c, { name = "style", value = "solid" })
root.trigger(c, { name = "sheet", value = "open" })
input = fake.find(root.render(c), function(n) return n.kind == "input" end)
input.onChange(c, { text = "float" })
row = marked(root.render(c))
check("solid return row: hover keeps accent tint", row ~= nil and row.hover ~= nil and string.find(row.hover, "accent", 1, true) ~= nil,
    row and row.hover)
-- Clicking the clear button clears the query.
local clearButton = key(root.render(c), "clear")
clearButton.onClick(c)
check("clear click: clears query", c.state.query == "" and c.state.sheet == true)
-- Empty search keeps a minimum body height in both solid and glass styles.
input = fake.find(root.render(c), function(n) return n.kind == "input" end)
input.onChange(c, { text = "zzzzzz" })
local emptySolid = key(root.render(c), "emptyBox")
check("empty search (solid): keeps minimum height", emptySolid ~= nil and emptySolid.h == 160, emptySolid and emptySolid.h)
local emptyText = key(emptySolid, "empty")
check("empty search: a long query stays on one capped line", emptyText ~= nil and emptyText.lines == 1
    and emptyText.maxWidth ~= nil and emptyText.maxWidth <= emptySolid.w, emptyText and emptyText.maxWidth)
root.trigger(c, { name = "style", value = "glass" })
local emptyGlassTree = root.render(c)
local emptyGlass = key(emptyGlassTree, "emptyBox")
local glassSheet = key(emptyGlassTree, "sheet")
check("empty search (glass): keeps minimum height", emptyGlass ~= nil and emptyGlass.h == 160
    and glassSheet ~= nil and glassSheet.h >= 226, glassSheet and glassSheet.h)
key(emptyGlassTree, "clear").onClick(c)
local cleared = root.render(c)
check("clear click: the button goes with the query", c.state.query == "" and key(cleared, "clear") == nil)
fake.find(cleared, function(n) return n.kind == "input" end).onCancel(c)
check("esc after clearing: closes sheet", c.state.sheet == false)

-- Escape on the sheet: clears the query, then closes it.
fresh()
local esc = context("1")
root.trigger(esc, { name = "sheet", value = "open" })
esc.state.query = "abc"
local sheetNode = fake.find(key(root.render(esc), "sheetLayer"), function(n) return n.onKey ~= nil end)
sheetNode.onKey(esc, { key = "space" })
check("sheet: other keys leave it", esc.state.sheet == true and esc.state.query == "abc")
sheetNode.onKey(esc, { key = "escape" })
check("sheet: Escape clears the query", esc.state.sheet == true and esc.state.query == "")
sheetNode.onKey(esc, { key = "escape" })
check("sheet: Escape closes it", esc.state.sheet == false)

-- A press outside the sheet closes it, unless another element of the island takes the press.
fresh()
local outside = context("1")
root.trigger(outside, { name = "sheet", value = "open" })
local panelNode = fake.find(key(root.render(outside), "sheetLayer"), function(n) return n.onOutsidePress ~= nil end)
panelNode.onOutsidePress(outside, { claimed = true })
check("sheet: a claimed press outside keeps it", outside.state.sheet == true)
panelNode.onOutsidePress(outside, { claimed = false })
check("sheet: a press outside closes it", outside.state.sheet == false)

-- The column map keeps a run start per workspace only while the workspace is there.
fresh()
local mc = context("1")
mc.data.visibleContainers = 2
local cols = { { id = "a", column = 1 }, { id = "b", column = 2 }, { id = "c", column = 3 } }
for _, ws in { "1", "2", "old", "3" } do
    mc.data.island.navigation = { workspace = ws, layout = "niri", focused = "a", windows = cols }
    if ws == "old" then
        mc.data.workspaces = { { id = "1", focused = true }, { id = "2" }, { id = "old" } }
    else
        mc.data.workspaces = { { id = "1", focused = true }, { id = "2" }, { id = "3" } }
    end
    root.render(mc)
end
check("column map: a gone workspace's start is dropped", mc.state.mapStarts.old == nil and mc.state.mapStarts["1"] ~= nil
    and mc.state.mapStarts["2"] ~= nil and mc.state.mapStarts["3"] ~= nil)

-- Bad JSON: the log gives json.decode's reason (OmniShell's returns nil and the reason).
omniwm = fake.omniwm()
local quiet = { decode = function(_text: string): (any, string?) return nil, "bad JSON at 2" end }
root = makeRoot({ ui = fake.ui, omniwm = omniwm, json = quiet })
local badCtx = context("1")
badCtx.data.vars = { ["signpost.sheet.1"] = "{x", ["signpost.sheet.count"] = "1",
    ["signpost.sheet.version"] = cheatsheet.version("{x") }
badCtx.state.sheet = true
root.render(badCtx)
check("bad sheet JSON: reason logged", omniwm.logs[#omniwm.logs] == "signpost: cheat-sheet data: bad JSON at 2",
    omniwm.logs[#omniwm.logs])
local logged = #omniwm.logs
root.render(badCtx)
root.render(badCtx)
check("bad sheet JSON: not decoded and logged again on every render", #omniwm.logs == logged, #omniwm.logs)

-- OmniShell's island toggle opens and closes the sheet on its display.
fresh()
local tg, tgAway = context("1"), context("2")
tgAway.data.island.display = "DELL"
root.trigger(tg, { name = "toggle", value = "PHL" })
root.trigger(tgAway, { name = "toggle", value = "PHL" })
check("toggle: opens the sheet on its display", tg.state.sheet == true and tgAway.state.sheet ~= true)
root.trigger(tg, { name = "toggle", value = "PHL" })
check("toggle: closes it again", tg.state.sheet == false)

-- Hairlines follow the display's scale, also when it changes while the sheet is open.
fresh()
c = withSheet(context("1"))
c.select = function(k1: string, k2: string) local t = c.data[k1]; return t and t[k2] end
root.trigger(c, { name = "sheet", value = "toggle" })
local function edge(): number
    local content = fake.find(root.render(c), function(n) return n.key == "content" end)
    return content.borderWidth
end
local function separator(): number
    return fake.find(root.render(c), function(n) return n.key == "line" and n.fill ~= nil end).h
end
check("hairline: half a point without a scale", edge() == 0.5 and separator() == 0.5, edge())
c.data.bar.scale = 1
check("hairline: a point on a 1x display", edge() == 1 and separator() == 1, edge())
c.data.bar.scale = 2
check("hairline: half a point on Retina", edge() == 0.5 and separator() == 0.5, edge())

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: root")
