-- Run: tests/run.sh (or: luau tests/root.test.luau)
-- The whole widget (root.luau, which init.luau hands OmniShell's globals) against fake globals:
-- triggers, notices, the column map, the meeting chip, components and the cheat sheet.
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

-- A notice goes to the focused display only, with or without a workspace bar.
fresh()
local here, there, barless = context("1"), context("2"), context("1", false)
for _, c in { here, there, barless } do
    root.trigger(c, { name = "show", value = '{"title":"Hello","text":"there"}' })
end
check("notice: on the focused display", key(root.render(here), "notice") ~= nil)
check("notice: not on another", key(root.render(there), "notice") == nil)
check("notice: focused display without a bar", key(root.render(barless), "notice") ~= nil)
omniwm.fire()
check("notice: gone when its timer fires", key(root.render(here), "notice") == nil)

-- The pointer on a notice keeps it up and shows a close button; off it, the notice goes soon.
local function piece(c) return fake.find(root.render(c), function(n) return n.onHover ~= nil end) end
local function close(c) return fake.find(root.render(c), function(n) return n.key == "close" end) end
root.trigger(here, { name = "show", value = '{"title":"Hello","seconds":20}' })
check("hover: no close button before", close(here) == nil)
piece(here).onHover(here, { phase = "began" })
local closeBtn = close(here)
local closeBody = closeBtn and key(closeBtn, "body")
check("hover: close button", closeBtn ~= nil and closeBtn.help == "Dismiss")
check("hover: close button blurs like the style's frosted surfaces", closeBtn ~= nil and closeBtn.blurRadius == 30,
    closeBtn and closeBtn.blurRadius)
check("hover: close button has no wash-out hover fill", closeBtn ~= nil and closeBtn.hover == nil
    and closeBody ~= nil and closeBody.hover == nil)
check("hover: close button splits material and fill for Reduce Transparency", closeBtn ~= nil and closeBtn.material == "thin"
    and closeBtn.fill == nil and closeBody ~= nil and closeBody.fill ~= nil and closeBody.material == nil)
omniwm.fire()
check("hover: stays up past its time", key(root.render(here), "notice") ~= nil)
piece(here).onHover(here, { phase = "changed" })
check("hover: moving on the card is not leaving", #omniwm.timers == 0 and close(here) ~= nil, #omniwm.timers)
piece(here).onHover(here, { phase = "ended" })
check("hover: goes soon after", #omniwm.timers == 1 and omniwm.timers[1].seconds == 4, omniwm.timers[1] and omniwm.timers[1].seconds)
check("hover: no close button after", close(here) == nil)
piece(here).onHover(here, { phase = "began" })
close(here).onClick(here)
check("hover: close button dismisses", here.state.notice == nil and key(root.render(here), "notice") == nil)
omniwm.fire()
root.trigger(here, { name = "show", value = '{"title":"Quick","seconds":2}' })
piece(here).onHover(here, { phase = "began" })
piece(here).onHover(here, { phase = "ended" })
check("hover: a short notice keeps its own time", omniwm.timers[#omniwm.timers].seconds == 2)
omniwm.fire()

-- Glass notice: text and detail share the second line when they fit; when they don't, the
-- detail gets a third line of its own instead of being cut off.
local function textOf(tree: any, k: string): string?
    local n = key(tree, k)
    return n and n.text
end
fresh()
local g = context("1")
root.trigger(g, { name = "show", value = '{"title":"Done","text":"ok","detail":"3 skipped","look":"glass"}' })
check("glass: short text and detail on one line", textOf(root.render(g), "second") == "ok · 3 skipped", textOf(root.render(g), "second"))
check("glass: short, no third line", key(root.render(g), "detail") == nil)
root.trigger(g, { name = "show", value = '{"title":"Deploy finished","look":"glass",'
    .. '"text":"All 14 services healthy, 3 warnings about deprecated config keys were logged",'
    .. '"detail":"See the release notes"}' })
check("glass: long text keeps its own line", textOf(root.render(g), "second") == "All 14 services healthy, 3 warnings about deprecated config keys were logged", textOf(root.render(g), "second"))
check("glass: long, detail on a third line", textOf(root.render(g), "detail") == "See the release notes", textOf(root.render(g), "detail"))

-- A short glass notice held at its minimum width sits in the middle: even room on both sides.
fresh()
local short = context("1")
short.format = { measure = function(text: string, _) return #text * 6, 14 end }
root.trigger(short, { name = "show", value = '{"title":"Hi","look":"glass"}' })
local st, en = key(root.render(short), "start"), key(root.render(short), "end")
check("glass: short notice centred", st ~= nil and en ~= nil and st.w == en.w and st.w > 4, st and st.w)

-- The meeting chip is as wide as its measured text, not the spare-room estimate.
fresh()
local mc = context("1")
mc.format = { measure = function(text: string, _) return 120, 14 end }
root.trigger(mc, { name = "meeting", value = '{"app":"zoom.us"}' })
local chipText = key(root.render(mc), "text")
check("meeting: chip text measured", chipText ~= nil and chipText.maxWidth == 122, chipText and chipText.maxWidth)
mc.format = { measure = function(_text: string, _) return 180, 14 end }
chipText = key(root.render(mc), "text")
check("meeting: wider measured text isn't clipped at 156", chipText ~= nil and chipText.maxWidth == 182, chipText and chipText.maxWidth)
mc.format = { measure = function(_text: string, _) return 300, 14 end }
chipText = key(root.render(mc), "text")
check("meeting: measured text capped at 240", chipText ~= nil and chipText.maxWidth == 240, chipText and chipText.maxWidth)
check("notice: host events ignored", (function()
    root.trigger(here, { source = "host", name = "show", value = '{"title":"x"}' })
    return here.state.notice == nil
end)())

-- A refused timer: the notice is skipped (it could never hide) and logged.
fresh()
omniwm.refuseTimers = true
local c = context("1")
root.trigger(c, { name = "show", value = '{"title":"Hello"}' })
check("refused timer: no notice", c.state.notice == nil and key(root.render(c), "notice") == nil)
check("refused timer: logged", string.find(omniwm.logs[1] or "", "notice timer", 1, true) ~= nil, omniwm.logs[1])

-- A bad notice is logged, not shown.
fresh()
c = context("1")
root.trigger(c, { name = "show", value = '{"text":"no title"}' })
check("bad notice: logged", string.find(omniwm.logs[1] or "", "title is required", 1, true) ~= nil, omniwm.logs[1])

-- A window notice: bottom of the window, decorative all through, rising from below.
fresh()
c = context("1")
root.trigger(c, { name = "show", value = '{"title":"Floating","windowX":100,"windowY":100,"windowW":800,"windowH":600}' })
local tree = root.render(c)
local win = key(tree, "window")
check("window notice: placed at the window", win ~= nil and win.dx == 100 and win.dy == 100 and win.w == 800)
local clickable = fake.find(win and win[1], function(n)
    return n.kind ~= "glass" and n.kind ~= "shape" and n.decorative ~= true
end)
check("window notice: every node decorative", clickable == nil, clickable and clickable.kind)
local placed = fake.find(win, function(n) return n.align == "bottom" end)
check("window notice: at the bottom", placed ~= nil and placed.dy == -28)
check("window notice: rises from below", placed ~= nil and placed.appear and placed.appear.dy > 0,
    placed and placed.appear and placed.appear.dy)
-- The next notice at the top of the display is clickable again (no decorative state left over).
root.trigger(c, { name = "show", value = '{"title":"Plain"}' })
local top = fake.find(root.render(c), function(n) return n.onClick ~= nil end)
check("top notice after a window notice: clickable", top ~= nil and top.decorative ~= true)

-- noticePosition = "top": at the top of the window, sliding down as before.
c.data.vars["signpost.noticePosition"] = "top"
root.trigger(c, { name = "show", value = '{"title":"Floating","windowX":100,"windowY":100,"windowW":800,"windowH":600}' })
placed = fake.find(root.render(c), function(n) return n.align == "top" and n.dy == 28 end)
check("noticePosition top: at the window's top", placed ~= nil and placed.appear.dy < 0)

-- positions: a notice placed at the bottom right, rising from below; past the chip when they share a spot.
fresh()
local pc = context("1")
pc.data.vars["signpost.position.notice"] = "bottomTrailing 0 0"
root.trigger(pc, { name = "show", value = '{"title":"Corner"}' })
local corner = fake.find(root.render(pc), function(n) return n.onHover ~= nil end)
check("positions: notice at the bottom right", corner ~= nil and corner.align == "bottomTrailing" and corner.dx == -16
    and corner.dy == -(1080 - (24 + 990) + 18) and corner.appear.dy > 0, corner and corner.dy)
-- The HUD: low in the middle by default, as on older macOS; it has its own position.
root.trigger(pc, { name = "show", value = '{"title":"Volume","look":"hud"}' })
local hudNode = fake.find(root.render(pc), function(n) return n.onHover ~= nil end)
check("hud: low in the middle", hudNode ~= nil and hudNode.align == "bottom" and hudNode.dx == 0
    and hudNode.dy == -(1080 - (24 + 990) + 120), hudNode and hudNode.dy)
pc.data.vars["signpost.position.hud"] = "center 0 0"
hudNode = fake.find(root.render(pc), function(n) return n.onHover ~= nil end)
check("hud: own position", hudNode ~= nil and hudNode.align == "center" and hudNode.dy == 0)
pc.data.vars["signpost.position.hud"] = "bottomLeading 0 0"
hudNode = fake.find(root.render(pc), function(n) return n.onHover ~= nil end)
check("hud: low in a bottom corner, not lifted", hudNode ~= nil and hudNode.dy == -(1080 - (24 + 990) + 18), hudNode and hudNode.dy)
root.trigger(pc, { name = "show", value = '{"title":"Corner"}' })
pc.data.vars["signpost.position.meetingChip"] = "bottomTrailing 0 0"
root.trigger(pc, { name = "meeting", value = '{"app":"zoom.us"}' })
local chipNode = key(root.render(pc), "chip")
corner = fake.find(root.render(pc), function(n) return n.onHover ~= nil end)
check("positions: chip moved", chipNode ~= nil and chipNode.align == "bottomTrailing" and chipNode.appear.dy > 0)
check("positions: notice above the chip in the same spot", corner ~= nil
    and corner.dy == -(1080 - (24 + 990) + 18) - (26 + 6), corner and corner.dy)

-- The meeting chip: on the call's display; a notice at the top goes under it.
fresh()
c = context("1")
root.trigger(c, { name = "meeting", value = '{"app":"zoom.us","bundle":"us.zoom.xos"}' })
root.trigger(c, { name = "show", value = '{"title":"Hello"}' })
tree = root.render(c)
check("meeting: chip shows", key(tree, "meeting") ~= nil)
-- A child's own align places it in its parent: without one the chip would sit mid-screen.
check("meeting: chip at the top", (key(tree, "chip") or {}).align == "top", (key(tree, "chip") or {}).align)
local notice = fake.find(key(tree, "notice"), function(n) return n.onHover ~= nil end)
check("meeting: notice under the chip", notice ~= nil and notice.dy == 24 + 8 + 26 + 6, notice and notice.dy)
root.trigger(c, { name = "meeting", value = "off" })
tree = root.render(c)
notice = fake.find(key(tree, "notice"), function(n) return n.onHover ~= nil end)
check("meeting off: chip gone, notice back up", key(tree, "meeting") == nil and notice.dy == 32)
root.trigger(c, { name = "meeting", value = "{bad" })
check("meeting: bad JSON logged", #omniwm.logs == 1)

-- The chip as the config half sends it now: the shell value signpost.meetingChip, which
-- needs no trigger and is there when the island comes back from a reload.
fresh()
c = context("1")
c.data.vars["signpost.meetingChip"] = '{"app":"zoom.us","bundle":"us.zoom.xos"}'
check("meeting value: chip shows", key(root.render(c), "meeting") ~= nil)
c.data.vars["signpost.meetingChip"] = nil
check("meeting value unset: chip gone", key(root.render(c), "meeting") == nil)
c.data.vars["signpost.meetingChip"] = "{bad"
local logsBefore = #omniwm.logs
root.render(c)
root.render(c)
check("meeting value: bad JSON logged once", #omniwm.logs == logsBefore + 1)

-- The column map: shows on the focused display when the focused column changes, even though
-- the island holds no keyboard focus (island.focused is false then).
fresh()
c = context("1")
c.data.island.focused = false
local nav = c.data.island.navigation
nav.windows = { { id = "a", column = 1 }, { id = "b", column = 2 }, { id = "c", column = 3 } }
check("map: not for the first snapshot", key(root.render(c), "columnMap") == nil)
nav.focused = "b"
check("map: shows when the column changes", key(root.render(c), "columnMap") ~= nil)
check("map: pill at the bottom", (key(root.render(c), "pill") or {}).align == "bottom", (key(root.render(c), "pill") or {}).align)

c.data.vars["signpost.position.columnMap"] = "topTrailing 0 4"
local movedMap = key(root.render(c), "pill")
check("map: moved by its position var", movedMap ~= nil and movedMap.align == "topTrailing" and movedMap.dy == 24 + 8 + 4
    and movedMap.dx == -16 and movedMap.appear.dy < 0, movedMap and movedMap.dy)
c.data.vars["signpost.position.columnMap"] = nil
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

-- Components: a chip toggles its panel; a press outside closes it unless the island takes it.
fresh()
c = context("1")
c.data.components = { { id = "tokyo", widget = "world-clock" } }
c.data.catalog = { { widget = "world-clock", views = { "compact", "expanded" } } }
tree = root.render(c)
local chip = fake.find(tree, function(n) return n.kind == "component" and n.id == "tokyo" and n.onClick ~= nil end)
check("components: chip", chip ~= nil)
chip.onClick(c)
tree = root.render(c)
local panel = fake.find(tree, function(n) return n.onOutsidePress ~= nil end)
check("components: panel opens", panel ~= nil)
-- Clicking the chip again: the outside press comes first, claimed by the chip; then its click.
panel.onOutsidePress(c, { claimed = true })
chip.onClick(c)
check("components: second click closes", fake.find(root.render(c), function(n) return n.onOutsidePress ~= nil end) == nil)
chip.onClick(c)
panel = fake.find(root.render(c), function(n) return n.onOutsidePress ~= nil end)
panel.onOutsidePress(c, { claimed = false })
check("components: press elsewhere closes", c.state.component == nil)

check("components: shown at once without hover mode", key(root.render(c), "zone") == nil
    and fake.find(root.render(c), function(n) return n.kind == "component" end) ~= nil)

-- Pomodoro opens in a pure black notch with concave ears and top-anchored spring animations.
fresh()
local pcDark = context("1")
pcDark.data.components = { { id = "pomodoro", widget = "signpost-pomodoro" } }
pcDark.data.catalog = { { widget = "signpost-pomodoro", views = { "compact", "expanded" } } }
local pomoChipDark = fake.find(root.render(pcDark), function(n) return n.kind == "component" and n.id == "pomodoro" end)
pomoChipDark.onClick(pcDark)
local pomoTree = root.render(pcDark)
local pomoPanel = fake.find(pomoTree, function(n) return n.onOutsidePress ~= nil end)
local pomoBody = key(pomoPanel, "notchBody-pomodoro")
local pomoShape = key(pomoPanel, "shape")
check("components: pomodoro uses pure black notch anchored to top with exit on direct panel child",
    pomoPanel ~= nil and pomoPanel.dy == 0 and pomoBody ~= nil and pomoBody.fill == "#000000" and pomoBody.material == nil
    and pomoShape ~= nil and pomoShape.mask == true
    and pomoPanel.appear and pomoPanel.appear.anchor and pomoPanel.appear.anchor.y == 0
    and pomoPanel.exit and pomoPanel.exit.anchor and pomoPanel.exit.anchor.y == 0
    and type(pomoPanel.exit.animate) == "table" and type(pomoPanel.exit.animate.duration) == "number",
    pomoPanel and pomoPanel.key)
-- In hover mode with Pomodoro alone, the unified notch replaces the separate strip pill,
-- and the panel wrapper stays mounted when hidden so `exit` can play.
pcDark.data.vars["signpost.components"] = "hover"
pcDark.state.revealed = true
local hoverNotchTree = root.render(pcDark)
check("components: hover mode single pomodoro hides separate strip",
    key(hoverNotchTree, "middle") == nil and key(hoverNotchTree, "left") == nil
    and key(hoverNotchTree, "panel")[1].key == "notch-pomodoro")
pcDark.state.revealed = nil
local hiddenNotchTree = root.render(pcDark)
check("components: hidden hover keeps empty panel wrapper mounted for exit animation",
    key(hiddenNotchTree, "panel") ~= nil and #key(hiddenNotchTree, "panel") == 0)

-- Hide until hover: only a clear zone over the notch until the pointer reaches it.
fresh()
c = context("1")
c.data.vars["signpost.components"] = "hover"
c.data.island.notch = { x = 860, w = 200, h = 32 }
c.data.components = { { id = "tokyo", widget = "world-clock" }, { id = "pomo", widget = "pomodoro" } }
c.data.catalog = { { widget = "world-clock", views = { "compact", "expanded" } },
    { widget = "pomodoro", views = { "compact", "expanded" } } }
local function chips(t) return fake.find(t, function(n) return n.kind == "component" end) end
local function panelOf(t) return fake.find(t, function(n) return n.onOutsidePress ~= nil end) end
tree = root.render(c)
local zone = key(tree, "zone")
-- The offset is on the wrapper: OmniShell doesn't draw a box moved by its own dx in a wider stack.
check("hover: zone over the notch", zone ~= nil and key(tree, "hoverZone").dx == 860 and zone.w == 200 and zone.h == 32
    and key(tree, "hoverZone").w == 200, key(tree, "hoverZone").dx)
check("hover: zone is clear, with a dwell", zone.fill == "#00000001" and zone.hoverDelay > 0 and zone.hoverGrace > 0)
check("hover: no chips while hidden", chips(tree) == nil)
zone.onHover(c, { phase = "began" })
tree = root.render(c)
check("hover: chips after the pointer reaches the notch", chips(tree) ~= nil and key(tree, "zone") ~= nil)
-- The zone is drawn last, so the strip never covers it and a still pointer keeps it up.
local layerKids = key(tree, "components")
check("hover: zone on top", layerKids[#layerKids].key == "hoverZone" or (layerKids[#layerKids].key == "panel" and layerKids[#layerKids - 1].key == "hoverZone"))
local leftRow = key(tree, "componentsleft")
check("hover: strip slides down", leftRow.appear.dy == -32 and leftRow.exit.dy == -32 and leftRow.onHover ~= nil)
check("hover: the first panel opens with it", panelOf(tree) ~= nil and panelOf(tree).id == "tokyo")
local pomoChip = fake.find(tree, function(n) return n.kind == "component" and n.id == "pomo" end)
-- Pointer from the notch onto a chip: the strip takes it before the zone's grace ends.
key(tree, "componentsright").onHover(c, { phase = "began" })
zone.onHover(c, { phase = "ended" })
pomoChip.onHover(c, { phase = "began" })
tree = root.render(c)
panel = panelOf(tree)
check("hover: a chip opens its panel", panel ~= nil and panel.id == "pomo" and panel.onHover ~= nil)
-- Down into the panel, off the strip: still up.
panel.onHover(c, { phase = "began" })
key(tree, "componentsright").onHover(c, { phase = "ended" })
check("hover: panel keeps it revealed", chips(root.render(c)) ~= nil and panelOf(root.render(c)) ~= nil)
panel.onHover(c, { phase = "changed" })
check("hover: moving inside changes nothing", c.state.revealed == true)
panel.onHover(c, { phase = "ended" })
-- The strip drawn over the zone ends the zone's hover at once, before the pointer moves onto the
-- strip: Signpost waits its own grace before hiding.
tree = root.render(c)
check("hover: off everything, still up for the grace", chips(tree) ~= nil and #omniwm.timers == 1
    and omniwm.timers[1].seconds > 0)
omniwm.fire()
tree = root.render(c)
check("hover: pointer gone, all hidden", chips(tree) == nil and panelOf(tree) == nil and c.state.component == nil)
-- Back on within the grace: stays up.
key(tree, "zone").onHover(c, { phase = "began" })
key(tree, "zone").onHover(c, { phase = "ended" })
key(root.render(c), "componentsleft").onHover(c, { phase = "began" })
omniwm.fire()
check("hover: back within the grace, still up", chips(root.render(c)) ~= nil)
key(root.render(c), "componentsleft").onHover(c, { phase = "ended" })
omniwm.fire()
-- No notch: the zone sits in the top middle.
c.data.island.notch = nil
tree = root.render(c)
zone = key(tree, "zone")
check("hover: no notch, middle zone", zone.w == 200 and key(tree, "hoverZone").dx == 860 and zone.h == 24, key(tree, "hoverZone").dx)
-- Setting off again: everything shows at once.
c.data.vars["signpost.components"] = nil
tree = root.render(c)
check("hover off: chips, no zone", chips(tree) ~= nil and key(tree, "zone") == nil)

-- A component's alert: one notice on the focused display, once, also after a reload.
fresh()
local focused, other = context("1"), context("2")
for _, d in { focused, other } do
    d.data.components = { { id = "pomo", widget = "pomodoro", title = "Pomodoro" }, { id = "clock", widget = "world-clock" } }
    d.data.catalog = { { widget = "pomodoro", views = { "compact", "expanded" } }, { widget = "world-clock", views = { "compact" } } }
end
other.data.island.display = "LG"
root.render(focused); root.render(other)
check("alert: nothing without one", #omniwm.timers == 0)
omniwm.activities.pomo = { priority = 80, alert = { id = "3", title = "Focus done", text = "Time for a break", symbol = "cup.and.saucer.fill" } }
root.render(focused); root.render(other)
check("alert: a moment later, per display", #omniwm.timers == 2 and key(root.render(focused), "notice") == nil)
root.render(focused)
check("alert: asked once per display", #omniwm.timers == 2)
omniwm.fire()
check("alert: notice on the focused display", focused.state.notice ~= nil and focused.state.notice.title == "Focus done"
    and focused.state.notice.text == "Time for a break" and focused.state.notice.symbol == "cup.and.saucer.fill")
check("alert: not on another", other.state.notice == nil)
check("alert: saved", omniwm.stored.componentAlerts and omniwm.stored.componentAlerts.pomo == "3")
omniwm.fire()
root.render(focused)
check("alert: shown once", #omniwm.timers == 0)
-- After a reload (a new widget, same store): the saved id isn't shown again; a new one is.
local stored = omniwm.stored
fresh()
omniwm.stored = stored
omniwm.activities.pomo = { alert = { id = "3", title = "Focus done" } }
root.render(focused)
check("alert: not again after a reload", #omniwm.timers == 0)
omniwm.activities.pomo = { alert = { id = 4 } }
focused.state.notice = nil
root.render(focused)
omniwm.fire()
check("alert: no title, the component's", focused.state.notice ~= nil and focused.state.notice.title == "Pomodoro")
omniwm.activities.clock = { alert = { id = "x", accent = "plaid" } }
local before = #omniwm.timers -- the notice's own timer
root.render(focused)
check("alert: a bad one is logged, once", #omniwm.logs == 1 and #omniwm.timers == before, table.concat(omniwm.logs, " | "))
root.render(focused)
check("alert: bad one not retried", #omniwm.logs == 1)

-- Full-screen component takeover: mounts across every display when activity asks for "overlay",
-- keeps the wrapper mounted when inactive (for exit animation), and suppresses duplicate toast notices.
fresh()
local ov1, ov2 = context("1"), context("2")
for _, d in { ov1, ov2 } do
    d.data.components = { { id = "pomodoro", widget = "signpost-pomodoro", title = "Pomodoro" } }
    d.data.catalog = { { widget = "signpost-pomodoro", views = { "compact", "expanded", "overlay" } } }
end
ov2.data.island.display = "DELL"
local idleOvTree = root.render(ov1)
check("takeover: empty wrapper kept mounted while idle",
    key(idleOvTree, "takeover") ~= nil and #key(idleOvTree, "takeover") == 0)
omniwm.activities.pomodoro = {
    priority = 80,
    views = { "overlay" },
    alert = { id = "9", title = "Focus done", text = "Start break", symbol = "cup.and.saucer.fill", accent = "green" },
}
local activeOv1, activeOv2 = root.render(ov1), root.render(ov2)
local ovWrap1 = key(activeOv1, "overlay-pomodoro")
local ovComp1 = key(ovWrap1, "card-pomodoro")
local ovBlur1 = key(ovWrap1, "blur")
local ovWrap2 = key(activeOv2, "overlay-pomodoro")
check("takeover: mounts edge-to-edge blur + overlay component on every display",
    ovWrap1 ~= nil and ovWrap1.w == 1920 and ovWrap1.h == 1080
    and ovBlur1 ~= nil and ovBlur1.w == 1920 and ovBlur1.h == 1080 and ovBlur1.blurRadius == 64
    and ovComp1 ~= nil and ovComp1.view == "overlay"
    and ovWrap2 ~= nil and key(ovWrap2, "card-pomodoro") ~= nil)
check("takeover: has timed exit animation on direct child",
    ovWrap1 ~= nil and ovWrap1.exit ~= nil and type(ovWrap1.exit.animate) == "table" and ovWrap1.exit.animate.duration > 0)
check("takeover: suppresses duplicate small toast notice", #omniwm.timers == 0)

-- Look and style triggers: saved, and read from the store only once.
fresh()
c = context("1")
root.trigger(c, { name = "look", value = "hud" })
check("look: saved", omniwm.stored.look == "hud" and c.state.look == "hud")
root.trigger(c, { name = "look", value = "nope" })
check("look: unknown logged", #omniwm.logs == 1)
-- A removed look: the default look again, and a log line saying so.
root.trigger(c, { name = "look", value = "chip" })
check("look: removed one falls back", omniwm.stored.look == "" and c.state.look == "" and #omniwm.logs == 2
    and string.find(omniwm.logs[2], "removed", 1, true) ~= nil)
omniwm.logs = {}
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
local payload = cheatsheet.payload(settings, { hotkeys = {}, sheetHotkey = "Hyper+Slash" })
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
tree = root.render(c)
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
        { hotkeys = {}, sheetHotkey = "Hyper+Slash" })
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
c.data.island.size = { w = 1920, h = 1080 }
local escCap = key(tree, "esc")
check("sheet: Esc cap is clickable text", escCap ~= nil and escCap.cursor == "pointer" and escCap.onClick ~= nil
    and escCap.hover ~= escCap.fill and escCap[1] ~= nil and escCap[1].text == "Esc",
    escCap and escCap[1] and escCap[1].text)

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
-- Clicking the Esc cap clears a query, then closes the sheet.
escCap = key(root.render(c), "esc")
escCap.onClick(c)
check("esc cap click: clears query", c.state.query == "" and c.state.sheet == true)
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
    and glassSheet ~= nil and glassSheet.h >= 238, glassSheet and glassSheet.h)
escCap = key(emptyGlassTree, "esc")
escCap.onClick(c)
escCap = key(root.render(c), "esc")
escCap.onClick(c)
check("esc cap click twice: closes sheet", c.state.sheet == false)

-- Look details: the solid banner's lines start at the left (as the glass banner's do); the
-- glass look's second line is as legible as its title.
fresh()
c = context("1")
root.trigger(c, { name = "style", value = "solid" })
root.trigger(c, { name = "show", value = '{"title":"Banner","text":"a longer line under the title","look":"banner","accent":"amber"}' })
local bannerTree = key(root.render(c), "notice")
local lines = key(bannerTree, "lines")
check("solid banner: lines start at the left", lines ~= nil and lines.center == false and lines.align == "leading")
local bannerSub = lines and lines[2]
check("solid banner: subtitle capped to 1 line", bannerSub ~= nil and bannerSub.lines == 1, bannerSub and bannerSub.lines)
local bannerTitleRow = lines and lines[1]
check("solid banner: light-mode symbol uses darkened ink", bannerTitleRow ~= nil and bannerTitleRow[1].color == bannerTitleRow[2].color
    and string.sub(bannerTitleRow[1].color, 1, 1) == "#", bannerTitleRow and bannerTitleRow[1].color)
-- The solid style has only the banner and the HUD: glass and pill notices are drawn as its banner.
for _, look in { "glass", "pill" } do
    root.trigger(c, { name = "show", value = '{"title":"T","text":"in solid","look":"' .. look .. '"}' })
    tree = key(root.render(c), "notice")
    check("solid " .. look .. ": drawn as the banner", key(tree, "bar") ~= nil and key(tree, "lines") ~= nil)
end
-- The solid HUD: an opaque card with an accent bar along the top, no glass body.
root.trigger(c, { name = "show", value = '{"title":"T","text":"in solid","look":"hud","accent":"green"}' })
tree = key(root.render(c), "notice")
local bar = key(tree, "bar")
check("solid hud: opaque, accent bar on top", bar ~= nil and bar.align == "top" and bar.w > bar.h
    and fake.find(tree, function(n) return n.kind == "glass" end) == nil)
check("solid hud: light-mode symbol uses darkened ink", key(tree, "mark").color == key(tree, "label").color
    and string.sub(key(tree, "mark").color, 1, 1) == "#", key(tree, "mark").color)
check("solid hud: text allows 2 lines when there is no detail", key(tree, "text").lines == 2, key(tree, "text").lines)
root.trigger(c, { name = "show", value = '{"title":"T","text":"in solid","detail":"extra","look":"hud","accent":"green"}' })
tree = key(root.render(c), "notice")
check("solid hud: text and detail capped to 1 line when both show", key(tree, "text").lines == 1 and key(tree, "detail").lines == 1)
-- Glass banner hugs its measured text without extra trailing slack; glass HUD keeps accent symbol.
root.trigger(c, { name = "style", value = "glass" })
c.format = { measure = function(_text: string, _) return 200, 14 end }
root.trigger(c, { name = "show", value = '{"title":"Opened","text":"Messages","look":"banner"}' })
tree = key(root.render(c), "notice")
local glassBannerNode = fake.find(tree, function(n) return n.w ~= nil and n.h == 64 end)
check("glass banner: no stray +20 trailing slack", glassBannerNode ~= nil and glassBannerNode.w == 274,
    glassBannerNode and glassBannerNode.w)
c.format = nil
root.trigger(c, { name = "show", value = '{"title":"T","text":"in glass","look":"hud","accent":"green"}' })
tree = key(root.render(c), "notice")
check("glass hud: unbadged symbol keeps accent role", key(tree, "mark").color == "green", key(tree, "mark").color)
check("glass hud: text allows 2 lines when there is no detail", key(tree, "text").lines == 2, key(tree, "text").lines)
root.trigger(c, { name = "style", value = "solid" })
-- The solid meeting chip is an opaque card (no material to blur what's behind it).
root.trigger(c, { name = "meeting", value = '{"app":"zoom.us","bundle":"us.zoom.xos"}' })
local solidChip = key(root.render(c), "chip")
check("solid chip: opaque card", solidChip ~= nil and solidChip.fill == "surface" and solidChip.material == nil
    and solidChip.border ~= nil and solidChip.shadow ~= nil, solidChip and solidChip.fill)
-- An app without an icon (not installed): a camera on the chip, not a dashed square.
check("chip: camera when the app has no icon", (key(solidChip, "icon") or {}).placeholder == "video.fill")
root.trigger(c, { name = "meeting", value = "off" })
-- A notice naming a removed look shows in the default look.
root.trigger(c, { name = "show", value = '{"title":"T","look":"chip"}' })
check("removed look: shown in the default", key(root.render(c), "notice") ~= nil)
root.trigger(c, { name = "style", value = "glass" })
root.trigger(c, { name = "show", value = '{"title":"Glass","text":"second line","look":"glass"}' })
tree = key(root.render(c), "notice")
local label, second = key(tree, "label"), key(tree, "second")
check("glass look: second line in the text color", label ~= nil and second ~= nil and second.color == label.color
    and second.size == 12, second and second.color)

-- The pill: one line on native glass, plain title, the accent only on the symbol, no outline.
fresh()
c = context("1")
root.trigger(c, { name = "show", value = '{"title":"Pill","text":"one","detail":"two","look":"pill","accent":"green","symbol":"bolt"}' })
tree = key(root.render(c), "notice")
local pillLabel, pillText, pillSymbol = key(tree, "label"), key(tree, "text"), key(tree, "symbol")
check("pill: on native glass", fake.find(tree, function(n) return n.kind == "glass" end) ~= nil)
check("pill: plain title, accent on the symbol", pillLabel ~= nil and pillLabel.color == "foreground"
    and pillSymbol ~= nil and pillSymbol.color == "green", pillLabel and pillLabel.color)
check("pill: text and detail on the same line, muted", pillText ~= nil and pillText.text == "one · two"
    and pillText.color == "secondaryForeground" and pillText.lines == 1, pillText and pillText.text)
check("pill: no accent outline", fake.find(tree, function(n) return n.border == "green" end) == nil)
-- With an app, its icon stands in for the symbol; without an icon OmniShell draws the placeholder,
-- which is the notice's symbol (not a dashed square).
root.trigger(c, { name = "show", value = '{"title":"Pill","look":"pill","symbol":"bolt","bundle":"com.example.gone"}' })
tree = key(root.render(c), "notice")
check("pill with an app: icon instead of the symbol", key(tree, "icon") ~= nil and key(tree, "symbol") == nil)
for _, look in { "pill", "glass", "banner", "hud" } do
    root.trigger(c, { name = "show", value = '{"title":"T","look":"' .. look .. '","symbol":"bolt","bundle":"com.example.gone"}' })
    local shown = key(key(root.render(c), "notice"), "icon")
    check(look .. ": the symbol when the app has no icon", shown ~= nil and shown.placeholder == "bolt"
        and shown.color == nil, shown and shown.placeholder)
end
-- The glass HUD: plain title like the other glass looks, the accent on the mark.
root.trigger(c, { name = "show", value = '{"title":"Hud","look":"hud","accent":"green","symbol":"bolt"}' })
tree = key(root.render(c), "notice")
check("glass hud: plain title, accent mark, on glass", (key(tree, "label") or {}).color == "foreground"
    and (key(tree, "mark") or {}).color == "green" and fake.find(tree, function(n) return n.kind == "glass" end) ~= nil)

-- Light mode: accent text on the card is darker than the system color, and an amber badge's
-- symbol is dark, so both read.
local colorsModule = require("../shell/widgets/signpost/colors")
fresh()
local lightCtx = context("1")
omniwm.stored.style = "solid"
root.trigger(lightCtx, { name = "show", value = '{"title":"Low battery","accent":"amber","look":"banner"}' })
local solidTitle = fake.find(key(root.render(lightCtx), "notice"), function(n) return n.text == "Low battery" end)
check("light: solid title in a darker amber", solidTitle ~= nil and string.sub(solidTitle.color, 1, 1) == "#"
    and colorsModule.contrast(solidTitle.color, "#ffffff") >= 3, solidTitle and solidTitle.color)
omniwm.stored.style = nil
fresh()
lightCtx = context("1")
root.trigger(lightCtx, { name = "show", value = '{"title":"x","accent":"amber","look":"glass","bundle":"com.apple.Safari"}' })
local badge = key(key(root.render(lightCtx), "notice"), "badge")
check("light: dark symbol on an amber badge", badge ~= nil and badge[1].color == colorsModule.DARK_INK, badge and badge[1].color)
lightCtx.data.seconds = 900
root.trigger(lightCtx, { name = "alert", value = '{"title":"Standup","accent":"amber","start":1000,"url":"https://x.test"}' })
local lightAlert = root.render(lightCtx)
local countdown = key(lightAlert, "lead")
check("light: countdown reads on the card", countdown ~= nil and colorsModule.contrast(countdown.color, "#ffffff") >= 3,
    countdown and countdown.color)
local openButton = key(lightAlert, "open")
local openLabel = openButton and key(openButton, "label")
check("light: button label reads", openLabel ~= nil and openLabel.color == colorsModule.DARK_INK, openLabel and openLabel.color)

-- An alert: on every display, until answered; its button opens the URL and takes it off all.
fresh()
local d1, d2 = context("1"), context("2")
local meeting = '{"title":"All-Hands","url":"https://meet.google.com/abc-defg-hij","button":"Join",'
    .. '"start":1000,"until":4000}'
for _, c in { d1, d2 } do
    c.data.seconds = 900
    root.trigger(c, { name = "alert", value = meeting })
end
check("alert: on the focused display", key(root.render(d1), "alert") ~= nil)
check("alert: on another display too", key(root.render(d2), "alert") ~= nil)
local lead = key(root.render(d1), "lead")
check("alert: counts down", lead ~= nil and lead.text == "Starts in 2 min", lead and lead.text)
omniwm.fire()
check("alert: stays when its ticker fires", key(root.render(d1), "alert") ~= nil)
local open = key(root.render(d1), "open")
local dismissWithUrl = key(root.render(d1), "dismiss")
check("alert: has its button", open ~= nil and open.onClick ~= nil)
check("alert: primary button has no wash-out hover fill", open ~= nil and open.hover == nil)
check("alert: primary button fades a little on hover", open ~= nil and open.hoverOpacity ~= nil and open.hoverOpacity < 1)
check("alert: primary button label capped", open ~= nil and key(open, "label").maxWidth == 256)
check("alert: dismiss keeps hover fill", dismissWithUrl ~= nil and dismissWithUrl.hover ~= nil)
if open then open.onClick(d1) end
check("alert: button opens the URL", omniwm.opened[1] == "https://meet.google.com/abc-defg-hij", omniwm.opened[1])
check("alert: button takes it off here", key(root.render(d1), "alert") == nil)
check("alert: and asks the others to drop it", omniwm.ran[#omniwm.ran] == "shell trigger signpost alert off",
    omniwm.ran[#omniwm.ran])
root.trigger(d2, { name = "alert", value = "off" })
check("alert: off takes it down", key(root.render(d2), "alert") == nil)

fresh()
local d3 = context("1")
d3.data.seconds = 900
root.trigger(d3, { name = "alert", value = '{"title":"No link"}' })
local noLinkTree = root.render(d3)
local noLinkButtons = key(noLinkTree, "buttons")
check("alert: no URL, no button", key(noLinkTree, "open") == nil)
check("alert: always a Dismiss", key(noLinkTree, "dismiss") ~= nil)
check("alert: no URL puts Dismiss on the trailing side", noLinkButtons ~= nil and noLinkButtons[1].key == "space"
    and noLinkButtons[2].key == "dismiss")
root.trigger(d3, { name = "alert", value = meeting })
d3.data.seconds = 4000
check("alert: gone once its time is up", key(root.render(d3), "alert") == nil)
root.trigger(d3, { name = "alert", value = '{"title":"x","url":"ftp://x"}' })
check("alert: a bad one is logged", string.find(omniwm.logs[#omniwm.logs] or "", "alert", 1, true) ~= nil)

-- Escape answers an alert, as Dismiss does; with the sheet open under it, the alert comes first.
fresh()
local esc = context("1")
esc.data.seconds = 900
root.trigger(esc, { name = "alert", value = '{"title":"Standup"}' })
local escCard = fake.find(root.render(esc), function(n) return n.onKey ~= nil end)
check("alert: takes Escape", escCard ~= nil and escCard.focusable == true and table.find(escCard.keys, "escape") ~= nil)
escCard.onKey(esc, { key = "space" })
check("alert: other keys leave it", esc.state.alert ~= nil)
escCard.onKey(esc, { key = "escape" })
check("alert: Escape dismisses it", esc.state.alert == nil and key(root.render(esc), "alert") == nil)
check("alert: Escape takes it off the others", omniwm.ran[#omniwm.ran] == "shell trigger signpost alert off")
root.trigger(esc, { name = "sheet", value = "open" })
root.trigger(esc, { name = "alert", value = '{"title":"Standup"}' })
local sheetNode = fake.find(key(root.render(esc), "sheetLayer"), function(n) return n.onKey ~= nil end)
sheetNode.onKey(esc, { key = "escape" })
check("alert over the sheet: Escape dismisses the alert", esc.state.alert == nil)
check("alert over the sheet: the sheet stays", esc.state.sheet == true)
local field = fake.find(key(root.render(esc), "sheetLayer"), function(n) return n.onCancel ~= nil end)
root.trigger(esc, { name = "alert", value = '{"title":"Again"}' })
field.onCancel(esc, {})
check("alert over the sheet: the field's Esc dismisses the alert too", esc.state.alert == nil and esc.state.sheet == true)
field.onCancel(esc, {})
check("no alert: Escape closes the sheet", esc.state.sheet == false)
root.trigger(esc, { name = "sheet", value = "open" })
root.trigger(esc, { name = "alert", value = '{"title":"Elsewhere","display":"display:9"}' })
sheetNode = fake.find(key(root.render(esc), "sheetLayer"), function(n) return n.onKey ~= nil end)
sheetNode.onKey(esc, { key = "escape" })
check("alert for another display: Escape closes the sheet", esc.state.sheet == false)

-- A press outside the sheet closes it, unless another element of the island (a notice over it)
-- takes the press.
fresh()
local outside = context("1")
root.trigger(outside, { name = "sheet", value = "open" })
local panelNode = fake.find(key(root.render(outside), "sheetLayer"), function(n) return n.onOutsidePress ~= nil end)
panelNode.onOutsidePress(outside, { claimed = true })
check("sheet: a claimed press outside keeps it", outside.state.sheet == true)
panelNode.onOutsidePress(outside, { claimed = false })
check("sheet: a press outside closes it", outside.state.sheet == false)

-- A notice that fails to draw (here OmniShell refusing its glass) is logged and taken down; the
-- rest of the island still draws.
omniwm = fake.omniwm()
local brittle = setmetatable({ glass = function() error("glass refused") end }, { __index = fake.ui })
root = makeRoot({ ui = brittle, omniwm = omniwm, json = fake.json })
local broken = context("1")
root.trigger(broken, { name = "show", value = '{"title":"Hi","look":"glass"}' })
root.trigger(broken, { name = "show", value = '{"title":"Hi","look":"glass","windowX":100,"windowY":100,"windowW":800,"windowH":600}' })
local okRender, brokenTree = pcall(root.render, broken)
check("broken notice: the island still renders", okRender and brokenTree ~= nil and key(brokenTree, "notice") == nil,
    if okRender then nil else brokenTree)
check("broken notice: logged", string.find(omniwm.logs[#omniwm.logs] or "", "glass refused", 1, true) ~= nil,
    omniwm.logs[#omniwm.logs])
check("broken notice: taken down", broken.state.notice == nil)
root.trigger(broken, { name = "show", value = '{"title":"Hi","look":"glass"}' })
okRender = pcall(root.render, broken)
check("broken notice at the top: the island still renders", okRender and broken.state.notice == nil)
-- A decoder that throws is caught too.
root = makeRoot({ ui = fake.ui, omniwm = omniwm, json = { decode = function() error("decoder broke") end } })
local okShow = pcall(root.trigger, broken, { name = "show", value = '{"title":"Hi"}' })
check("throwing decoder: logged, not raised", okShow and string.find(omniwm.logs[#omniwm.logs] or "", "decoder broke", 1, true) ~= nil,
    omniwm.logs[#omniwm.logs])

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

-- An alert for a display that isn't this one: not kept, and no ticker for it.
fresh()
local elsewhere = context("1")
elsewhere.data.seconds = 900
root.trigger(elsewhere, { name = "alert", value = '{"title":"Far","display":"display:9"}' })
check("alert for another display: not kept", elsewhere.state.alert == nil)
check("alert for another display: no ticker", #omniwm.timers == 0, #omniwm.timers)
root.trigger(elsewhere, { name = "alert", value = '{"title":"Here","display":"display:1"}' })
check("alert for this display: kept", elsewhere.state.alert ~= nil and #omniwm.timers == 1)

-- Bad JSON: the log gives json.decode's reason (OmniShell's returns nil and the reason).
omniwm = fake.omniwm()
local quiet = { decode = function(_text: string): (any, string?) return nil, "bad JSON at 2" end }
root = makeRoot({ ui = fake.ui, omniwm = omniwm, json = quiet })
local badCtx = context("1")
root.trigger(badCtx, { name = "meeting", value = "{x" })
check("bad meeting JSON: reason logged", omniwm.logs[#omniwm.logs] == "signpost: meeting chip: bad JSON at 2",
    omniwm.logs[#omniwm.logs])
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

-- Review fixes: stale hover events, stale displays, the island toggle.
-- A notice that replaces one under the pointer keeps its own time: the old card's "ended" is no leave.
fresh()
local hv = context("1")
root.trigger(hv, { name = "show", value = '{"title":"First"}' })
local oldPiece = fake.find(root.render(hv), function(n) return n.onHover ~= nil end)
oldPiece.onHover(hv, { phase = "began" })
root.trigger(hv, { name = "show", value = '{"title":"Second","seconds":30}' })
oldPiece.onHover(hv, { phase = "ended" })
check("hover: a replaced card's leave keeps the new notice's time",
    omniwm.timers[#omniwm.timers].seconds == 30 and not hv.state.hovered, omniwm.timers[#omniwm.timers].seconds)
-- A leave without an enter changes nothing either.
local newPiece = fake.find(root.render(hv), function(n) return n.onHover ~= nil end)
local timersBefore = #omniwm.timers
newPiece.onHover(hv, { phase = "ended" })
check("hover: a leave without an enter", #omniwm.timers == timersBefore and omniwm.timers[#omniwm.timers].seconds == 30)

-- An alert for a display that was renumbered since: taken down, its ticker stopped.
fresh()
local gone = context("1")
gone.data.seconds = 900
root.trigger(gone, { name = "alert", value = '{"title":"Here","display":"PHL"}' })
check("alert: for this display", key(root.render(gone), "alert") ~= nil)
gone.data.island.display = "PHL-2"
check("alert: display renumbered, not drawn", key(root.render(gone), "alert") == nil)
check("alert: display renumbered, dropped", gone.state.alert == nil and gone.state.alertTimer == nil)

-- OmniShell's island toggle opens and closes the sheet on its display.
fresh()
local tg, tgAway = context("1"), context("2")
tgAway.data.island.display = "DELL"
root.trigger(tg, { name = "toggle", value = "PHL" })
root.trigger(tgAway, { name = "toggle", value = "PHL" })
check("toggle: opens the sheet on its display", tg.state.sheet == true and tgAway.state.sheet ~= true)
root.trigger(tg, { name = "toggle", value = "PHL" })
check("toggle: closes it again", tg.state.sheet == false)

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: root")
