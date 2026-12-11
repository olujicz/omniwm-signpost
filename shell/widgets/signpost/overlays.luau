--!nonstrict
-- The island's other layers: the column map (niri workspaces, shown briefly when the focused
-- column changes; shell var signpost.columnMap = "off" turns it off), the meeting chip, and the
-- strip of island components with the open one's panel.
-- `deps` = { ui, omniwm, json }: OmniShell's globals in init.luau, fakes in tests.

local message = require("./message")
local context = require("./context")
local colors = require("./colors")
local columnmap = require("./columnmap")
local components = require("./components")
local frost = require("./frost")
local liquid = require("./liquid")
local placement = require("./placement")

local CHIP_H = 26 -- the meeting chip's height

return function(deps)
    local ui, omniwm, json = deps.ui, deps.omniwm, deps.json
    local overlays = { CHIP_H = CHIP_H }

    -- Column map ----------------------------------------------------------------------------

    local MAP_SECONDS = 1.3

    -- Drops the runs' starts of workspaces not in `workspaces` (ctx.data.workspaces) but `keep`.
    -- Without a workspace list it keeps them all.
    local function pruneStarts(starts, workspaces, keep: string)
        if not workspaces or #workspaces == 0 then return end
        local live = { [keep] = true }
        for _, w in workspaces do live[tostring(w.id)] = true end
        for id in starts do
            if not live[id] then starts[id] = nil end
        end
    end

    -- Shown for a moment when the focused column, the column count or the workspace changes; not
    -- for the first snapshot after loading. Only on the display that shows the focused workspace
    -- (island.focused is keyboard focus, held only while the sheet is open, so it can't tell). A
    -- change made while the map can't show (sheet open, display not focused) is still recorded, so
    -- it doesn't flash later.
    function overlays.columnMap(ctx, island, C)
        local MOTION = C.style.motion
        local state = ctx.state
        local quiet = (ctx.data.vars or {})["signpost.columnMap"] == "off" or state.sheet
            or not message.showsFocused(context.navWorkspace(island), context.focusedWorkspace(ctx))
        -- Visible Containers (per display; nil or 0 when off). Read on every render so OmniWM keeps
        -- sending it. The run's start is kept per workspace, quiet or not, so it follows scrolling.
        local nav = island.navigation
        local ws = if nav then tostring(nav.workspace) else ""
        state.mapStarts = state.mapStarts or {}
        local m = columnmap.model(nav, ctx.data.visibleContainers, state.mapStarts[ws])
        if m then
            -- A new workspace: drop the ones that are gone, so the table doesn't grow for good.
            if state.mapStarts[ws] == nil then pruneStarts(state.mapStarts, ctx.data.workspaces, ws) end
            state.mapStarts[ws] = m.first
        end
        local key = if m then m.key else ""
        if quiet then
            state.mapKey = key
            if state.mapTimer then
                state.mapTimer:cancel()
                state.mapTimer = nil
            end
            state.mapShown = false
            return nil
        end
        if key ~= state.mapKey then
            local seen = state.mapKey ~= nil
            state.mapKey = key
            if seen and m then
                if state.mapTimer then state.mapTimer:cancel() end
                state.mapTimer = omniwm.after(MAP_SECONDS, function()
                    state.mapTimer = nil
                    state.mapShown = false
                end)
                -- Without a timer it would never hide: show it only with one.
                state.mapShown = state.mapTimer ~= nil
            end
        end
        if not m or not state.mapShown then return nil end
        local row = { key = "segments", h = 6, gap = 5, align = "center" }
        for i = 1, m.count do
            local lit = i == m.focused
            -- A tabbed column (several windows) gets a faint outline; other on-screen columns are
            -- half lit (only with Visible Containers on).
            row[#row + 1] = ui.box{ key = "c" .. i, w = columnmap.width(m, i), h = 6, radius = 3,
                fill = if lit then C.segment elseif columnmap.inView(m, i) then C.segmentView else C.segmentDim,
                border = if m.tabs[i] > 1 and not lit then C.segmentTabs else nil, borderWidth = 1,
                animate = MOTION, decorative = true }
        end
        local width, height = island.size.w, island.size.h
        -- Above the Dock when usableRect says where it is (display-local); else near the bottom edge.
        -- Or where shell var signpost.position.columnMap puts it.
        local gap = height - message.usableBottom(island.usableRect, height)
        local pos = placement.read(ctx.data.vars, "columnMap", "bottom")
        local dx, dy = placement.offset(pos, (island.menuBar or 0) + 8, gap + 18)
        local appear = { opacity = 0, dy = if placement.flips(pos, "bottom") then -6 else 6, animate = MOTION }
        if C.style.liquidBlur then
            local w = 18 + 5 * (m.count - 1)
            for i = 1, m.count do
                w += columnmap.width(m, i)
            end
            return ui.stack{ key = "columnMap", w = width, h = height, align = "bottom",
                liquid({ key = "pill", align = pos.align, dx = dx, dy = dy, decorative = true,
                    appear = appear, exit = { opacity = 0, animate = 0.2 } },
                    w, 24, 12, colors.liquidLook(C, C.glass, C.style.liquidBlur), ui.stack, { align = "center", decorative = true, ui.row(row) }, ui) }
        end
        -- The solid style: an opaque card with the banner's outline and a soft shadow.
        return ui.stack{ key = "columnMap", w = width, h = height, align = "bottom",
            ui.stack{ key = "pill", pad = 9, radius = 12, fill = C.overlay,
                border = C.bannerBorder, borderWidth = 1,
                shadow = C.shadow, shadowRadius = 10, shadowOffset = { x = 0, y = 3 },
                align = pos.align, dx = dx, dy = dy, decorative = true,
                appear = appear, exit = { opacity = 0, animate = 0.2 },
                ui.row(row) } }
    end

    -- Meeting chip ---------------------------------------------------------------------------

    -- Room for "Meeting · notices paused" at 12 pt semibold (about 150 pt), with a little to spare;
    -- measured when OmniShell can, so the chip's padding is even on both sides.
    local CHIP_TEXT = "Meeting · notices paused"
    local CHIP_TEXT_W = 156
    local CHIP_TEXT_MAX = 240
    local function chipTextWidth(ctx): number
        local measure = ctx.format and ctx.format.measure
        if not measure then return CHIP_TEXT_W end
        local w = measure(CHIP_TEXT, { size = 12, weight = "semibold" })
        if type(w) ~= "number" then return CHIP_TEXT_W end
        return math.min(CHIP_TEXT_MAX, math.ceil(w) + 2)
    end

    -- Where the meeting chip sits: under the menu bar, or where shell var
    -- signpost.position.meetingChip puts it.
    function overlays.meetingPosition(ctx): placement.Position
        return placement.read(ctx.data.vars, "meetingChip", "top")
    end

    -- The meeting chip: the shell value signpost.meetingChip the config half sets, else one a
    -- `meeting` trigger left (an older config half). Decoded once per change.
    local chipText: string? = nil
    local chipValue: any = nil
    function overlays.meetingChip(ctx): any
        local raw = ctx.data.vars and ctx.data.vars["signpost.meetingChip"]
        if type(raw) ~= "string" then
            return ctx.state.meeting
        end
        if raw ~= chipText then
            chipText = raw
            local ok, data = pcall(json.decode, raw)
            chipValue = if ok and type(data) == "table" then data else nil
            if chipValue == nil then omniwm.log("signpost: meeting chip: not a JSON object") end
        end
        return chipValue
    end

    -- A quiet chip under the menu bar on the call's display while meeting mode is on. Decorative:
    -- clicks go to the window under it.
    function overlays.meeting(ctx, island, C)
        local MOTION = C.style.motion
        local m = overlays.meetingChip(ctx)
        if not m then return nil end
        if not context.isTarget(ctx, message, if type(m.display) == "string" then m.display else nil) then return nil end
        local height = island.size.h
        local pos = overlays.meetingPosition(ctx)
        local gap = height - message.usableBottom(island.usableRect, height)
        local dx, dy = placement.offset(pos, (island.menuBar or 0) + 6, gap + 12)
        -- The solid style's chip: an opaque card with the banner's outline and a soft shadow (the
        -- glass style moves the content onto native glass below).
        local chip = { key = "chip", h = CHIP_H, gap = 7, pad = 10, radius = 13, fill = C.overlay,
            border = C.bannerBorder, borderWidth = 1,
            shadow = C.shadow, shadowRadius = 10, shadowOffset = { x = 0, y = 3 },
            align = pos.align, dx = dx, dy = dy, decorative = true,
            appear = { opacity = 0, dy = if placement.flips(pos, "top") then 8 else -8, animate = MOTION },
            exit = { opacity = 0, animate = 0.16 },
            ui.box{ key = "dot", w = 8, h = 8, radius = 4, fill = C.alert, decorative = true } }
        if type(m.bundle) == "string" then
            -- OmniShell draws the placeholder when the app has no icon (it isn't installed).
            chip[#chip + 1] = ui.icon{ key = "icon", app = m.bundle, w = 16, h = 16, placeholder = "video.fill",
                decorative = true }
        end
        local textW = chipTextWidth(ctx)
        chip[#chip + 1] = ui.text{ key = "text", text = CHIP_TEXT, size = 12, weight = "semibold",
            color = C.text, decorative = true, lines = 1, maxWidth = textW }
        if C.style.liquidBlur then
            -- Native glass needs the chip's width: padding, dot, the icon if any, and room for the text.
            local w = 20 + 8 + 7 + textW + (if type(m.bundle) == "string" then 16 + 7 else 0)
            local outer = { key = "chip", align = chip.align, dx = chip.dx, dy = chip.dy, decorative = true,
                appear = chip.appear, exit = chip.exit }
            local content = { key = "row", gap = 7, pad = 10, center = true, decorative = true }
            for i = 1, #chip do
                content[i] = chip[i]
            end
            return ui.stack{ key = "meeting", w = island.size.w, h = island.size.h, align = "top",
                liquid(outer, w, CHIP_H, CHIP_H / 2, colors.liquidLook(C, C.glass, C.style.liquidBlur), ui.row, content, ui) }
        end
        return ui.stack{ key = "meeting", w = island.size.w, h = island.size.h, align = "top", ui.row(chip) }
    end

    -- Island components ---------------------------------------------------------------------

    local STRIP_FILL = "#000000"
    local PANEL_W = 360
    local ISLAND_CONTENT_W = 336
    local ISLAND_CONTENT_H = 160
    local ISLAND_EAR = 16
    local ISLAND_NOTCH_W = ISLAND_CONTENT_W + 32 + 2 * ISLAND_EAR
    local ISLAND_NOTCH_RADIUS = 26
    local ISLAND_PANEL_BORDER = "#ffffff1a"
    local ISLAND_PANEL_SHADOW = "#00000099"
    local NOTCH_OPEN = { response = 0.38, bounce = 0.18 }
    local NOTCH_CLOSE = { duration = 0.26, curve = "easeInOut" }
    local NOTCH_CONTENT_OPEN = { response = 0.30, bounce = 0.06 }

    -- True MacBook notch silhouette: concave top ears flaring into y = 0, smooth rounded bottom.
    local function notchPath(w: number, h: number, ear: number, radius: number): string
        local e = math.min(ear, w / 4, h / 2)
        local r = math.min(radius, (w - 2 * e) / 2, h - e)
        local right = w - e
        return string.format(
            "M0 0 Q%.2f 0 %.2f %.2f L%.2f %.2f Q%.2f %.2f %.2f %.2f L%.2f %.2f Q%.2f %.2f %.2f %.2f L%.2f %.2f Q%.2f 0 %.2f 0 Z",
            e, e, e,
            e, h - r,
            e, h, e + r, h,
            right - r, h,
            right, h, right, h - r,
            right, e,
            right, w
        )
    end

    -- Subtle side/bottom/ear contour inside the masked notch (open along y = 0 so the top bezel stays seamless).
    local function notchRimPath(w: number, h: number, ear: number, radius: number): string
        local e = math.min(ear, w / 4, h / 2)
        local r = math.min(radius, (w - 2 * e) / 2, h - e)
        local right = w - e
        local i = 0.5
        return string.format(
            "M%.2f %.2f Q%.2f %.2f %.2f %.2f L%.2f %.2f Q%.2f %.2f %.2f %.2f L%.2f %.2f Q%.2f %.2f %.2f %.2f L%.2f %.2f Q%.2f %.2f %.2f %.2f",
            i, i,
            e + i, i, e + i, e + i,
            e + i, h - r - i,
            e + i, h - i, e + r + i, h - i,
            right - r - i, h - i,
            right - i, h - i, right - i, h - r - i,
            right - i, e + i,
            right - i, i, w - i, i
        )
    end

    local function toggleComponent(ctx, id: string)
        ctx.state.component = if ctx.state.component == id then nil else id
    end

    -- A press outside the open panel closes it, unless another element of the island takes the
    -- press: a strip chip's own click then toggles (closing its panel, or opening another).
    local function closeComponent(ctx, e)
        if e and e.claimed then return end
        ctx.state.component = nil
    end

    -- Hide until hover (components.onHover): the pointer on the notch reveals the strip; on a
    -- chip it opens that chip's panel. Off all of them for HOVER_GRACE, everything goes back up.
    local HOVER_DELAY = 0.1
    local HOVER_GRACE = 0.35
    -- Nearly clear, so the zone takes the pointer but shows nothing.
    local ZONE_FILL = "#00000001"

    local function hide(state)
        state.revealed, state.component, state.hoverIn = nil, nil, nil
    end

    -- OmniShell ends the zone's hover as soon as the strip is drawn over it, before the pointer
    -- moves onto the strip, so off every part Signpost waits HOVER_GRACE itself before hiding.
    local function hoverPart(key: string)
        return function(next, event)
            -- Only "began" and "ended" say where the pointer is.
            if event.phase ~= "began" and event.phase ~= "ended" then return end
            local state = next.state
            local inside = components.track(state, key, event.phase == "began")
            if state.hideTimer then
                state.hideTimer:cancel()
                state.hideTimer = nil
            end
            if inside then
                -- On the notch: the first component with a larger view opens with the strip.
                if key == "zone" and not state.component then state.component = state.firstPanel end
                state.revealed = true
                return
            end
            if not state.revealed then return end
            local timer = omniwm.after(HOVER_GRACE, function()
                state.hideTimer = nil
                if not components.inside(state) then hide(state) end
            end)
            -- No timer: hide now rather than stay up.
            if timer then state.hideTimer = timer else hide(state) end
        end
    end

    local function stripItems(list, h: number, side: string?, MOTION, hover: boolean)
        local row = { key = "components" .. (side or ""), h = h, gap = 10, pad = 12, radius = h / 2,
            fill = STRIP_FILL, align = if side == "left" then "topTrailing" elseif side == "right" then "topLeading" else "top",
            appear = { opacity = 0, scale = 0.96, animate = MOTION }, exit = { opacity = 0, animate = 0.14 } }
        if hover then
            -- Slides down out of the top edge, and back up.
            row.appear = { opacity = 0, dy = -h, animate = MOTION }
            row.exit = { opacity = 0, dy = -h, animate = 0.2 }
            row.hoverGrace, row.onHover = HOVER_GRACE, hoverPart("strip" .. (side or ""))
        end
        for _, m in list do
            local id = m.id
            -- No tooltip in hover mode: it would show under the zone while the pointer rests there.
            local chip = { key = id, id = id, view = m.compact, help = if hover then nil else m.title,
                onClick = if m.expanded then function(next) toggleComponent(next, id) end else nil }
            if hover and m.expanded then
                chip.onHover = function(next, event)
                    if event.phase == "began" then next.state.component = id end
                end
            end
            row[#row + 1] = ui.component(chip)
        end
        return ui.row(row)
    end

    -- The strip sits on the menu bar, like a notch's island. With a notch it splits into two halves
    -- that hug it; else one capsule in the middle.
    function overlays.components(ctx, island, C)
        local MOTION = C.style.motion
        local list = components.mounts(ctx.data.components, ctx.data.catalog)
        if #list == 0 then
            ctx.state.component = nil
            return nil
        end
        local width, height = island.size.w, island.size.h
        local notch = island.notch
        local h = math.max(island.menuBar or 0, if notch then notch.h else 0, 24)
        local layer = { key = "components", w = width, h = height, align = "topLeading" }
        -- Kept mounted across show/hide so the panel's own `exit` animation always runs when removed.
        local panelLayer = { key = "panel", w = width, h = height, align = "top" }
        local hover = components.onHover(ctx.data.vars)
        local zoneLayer = nil
        if hover then
            local zone = components.zone(width, h, notch)
            -- The offset goes on the wrapper: a box moved by its own dx in a wider stack isn't drawn.
            -- Added last, so neither strip nor notch covers it under a still pointer.
            zoneLayer = ui.stack{ key = "hoverZone", w = zone.w, h = zone.h, dx = zone.x, align = "topLeading",
                ui.box{ key = "zone", w = zone.w, h = zone.h, fill = ZONE_FILL,
                    hoverDelay = HOVER_DELAY, hoverGrace = HOVER_GRACE, onHover = hoverPart("zone") } }
            ctx.state.firstPanel = nil
            for _, m in list do
                if m.expanded then
                    ctx.state.firstPanel = m.id
                    break
                end
            end
            if not ctx.state.revealed then
                ctx.state.component = nil
                layer[#layer + 1] = ui.stack(panelLayer)
                layer[#layer + 1] = zoneLayer
                return ui.stack(layer)
            end
        else
            ctx.state.revealed, ctx.state.hoverIn = nil, nil
        end
        local open = ctx.state.component
        local shown = nil
        for _, m in list do
            if m.id == open then shown = m end
        end
        local darkNotch = shown ~= nil and shown.expanded ~= nil and components.isDarkPanel(shown.widget)
        -- In hover mode with a single notch-style component (e.g. Pomodoro alone), the unified
        -- notch replaces the separate strip pill so one solid black notch drops out of the bezel.
        local hideStrip = hover and darkNotch and #list == 1
        if shown and shown.expanded then
            local panelNode
            if darkNotch then
                local topInset = if notch then notch.h + 8 elseif hideStrip then math.max(h, 24) + 6 else h + 8
                local notchH = topInset + ISLAND_CONTENT_H + 18
                local notchDx = if notch then (notch.x + notch.w / 2 - width / 2) else 0
                local notchBody = ui.stack{ key = "notchBody-" .. shown.id, w = ISLAND_NOTCH_W, h = notchH,
                    fill = STRIP_FILL,
                    ui.path{ key = "shape", w = ISLAND_NOTCH_W, h = notchH, viewBox = { 0, 0, ISLAND_NOTCH_W, notchH },
                        d = notchPath(ISLAND_NOTCH_W, notchH, ISLAND_EAR, ISLAND_NOTCH_RADIUS), mask = true },
                    ui.path{ key = "rim", w = ISLAND_NOTCH_W, h = notchH, viewBox = { 0, 0, ISLAND_NOTCH_W, notchH },
                        d = notchRimPath(ISLAND_NOTCH_W, notchH, ISLAND_EAR, ISLAND_NOTCH_RADIUS),
                        border = ISLAND_PANEL_BORDER, borderWidth = 1, decorative = true },
                    ui.component{ key = "panel-" .. shown.id, id = shown.id, view = shown.expanded,
                        w = ISLAND_CONTENT_W, align = "top", dy = topInset,
                        appear = { opacity = 0, dy = -8, scale = 0.95, delay = 0.06, animate = NOTCH_CONTENT_OPEN },
                        exit = { opacity = 0, dy = -6, scale = 0.95, animate = 0.10 } } }
                panelNode = ui.stack{ key = "notch-" .. shown.id, w = ISLAND_NOTCH_W, h = notchH,
                    align = "top", dx = notchDx, dy = 0,
                    shadow = ISLAND_PANEL_SHADOW, shadowRadius = 26, shadowOffset = { x = 0, y = 10 },
                    appear = { opacity = 0, scale = 0.2, anchor = { x = 0.5, y = 0 }, animate = NOTCH_OPEN },
                    exit = { opacity = 0, scale = 0.2, anchor = { x = 0.5, y = 0 }, animate = NOTCH_CLOSE },
                    onOutsidePress = closeComponent,
                    hoverGrace = if hover then HOVER_GRACE else nil,
                    onHover = if hover then hoverPart("panel") else nil,
                    notchBody }
            else
                panelNode = frost(ui.component, { key = "panel-" .. shown.id, id = shown.id, view = shown.expanded, w = PANEL_W,
                    align = "top", dy = h + 8, pad = 14, radius = 20, material = C.style.overlayMaterial, fill = C.panel,
                    border = C.rim or C.bannerBorder, borderWidth = if C.rim then colors.HAIRLINE else 1,
                    shadow = C.shadowStrong, shadowRadius = 24, shadowOffset = { x = 0, y = 8 },
                    appear = { opacity = 0, dy = -12, scale = 0.95, animate = MOTION },
                    exit = { opacity = 0, dy = -8, animate = 0.16 },
                    onOutsidePress = closeComponent,
                    hoverGrace = if hover then HOVER_GRACE else nil,
                    onHover = if hover then hoverPart("panel") else nil }, C.style.blur, ui.stack)
            end
            panelLayer[#panelLayer + 1] = panelNode
        else
            ctx.state.component = nil
        end
        -- Panel stays first in `layer` (and mounted even when empty) so strip chips sit above the
        -- notch bezel when both show, and `panelNode.exit` plays whenever the panel closes.
        layer[#layer + 1] = ui.stack(panelLayer)
        if not hideStrip then
            local left, right = components.split(list, notch ~= nil)
            if notch then
                layer[#layer + 1] = ui.stack{ key = "left", w = notch.x, h = h, align = "topLeading",
                    stripItems(left, h, "left", MOTION, hover) }
                if #right > 0 then
                    layer[#layer + 1] = ui.stack{ key = "right", w = math.max(0, width - notch.x - notch.w), h = h,
                        dx = notch.x + notch.w, align = "topLeading", stripItems(right, h, "right", MOTION, hover) }
                end
            else
                layer[#layer + 1] = ui.stack{ key = "middle", w = width, h = h, align = "topLeading", stripItems(left, h, nil, MOTION, hover) }
            end
        end
        -- Zone stays on top at y = 0..h so the notch/strip never covers it under a still pointer.
        if zoneLayer then layer[#layer + 1] = zoneLayer end
        return ui.stack(layer)
    end

    local TAKEOVER_OPEN = { response = 0.44, bounce = 0 }
    local TAKEOVER_CLOSE = { duration = 0.28, curve = "easeInOut" }

    -- Full-screen component takeover (e.g. Pomodoro's break screen) across every display.
    -- Keeps an empty wrapper mounted whenever a component supports `overlay`, so `exit` plays smoothly.
    function overlays.takeover(_ctx, island, list)
        local hasOverlay = false
        local active = nil
        local comps = omniwm.components
        for _, m in list or {} do
            if not m.overlay then continue end
            hasOverlay = true
            if active == nil and comps and comps.activity then
                local ok, activity = pcall(comps.activity, m.id)
                if ok and components.wantsOverlay(activity) then
                    active = m
                end
            end
        end
        if not hasOverlay then return nil end
        local width, height = island.size.w, island.size.h
        local layer = { key = "takeover", w = width, h = height, align = "center" }
        if active then
            layer[#layer + 1] = ui.stack{ key = "overlay-" .. active.id, w = width, h = height, align = "center",
                appear = { opacity = 0, animate = TAKEOVER_OPEN },
                exit = { opacity = 0, animate = TAKEOVER_CLOSE },
                -- Edge-to-edge heavy blur + deep neutral scrim so nothing on any display is readable.
                ui.box{ key = "blur", w = width, h = height, material = "regular", blurRadius = 64, saturation = 1.25 },
                ui.box{ key = "veil", w = width, h = height, fill = "#080a10cc" },
                ui.component{ key = "card-" .. active.id, id = active.id, view = active.overlay,
                    align = "center", props = { w = width, h = height },
                    appear = { opacity = 0, scale = 0.96, animate = TAKEOVER_OPEN },
                    exit = { opacity = 0, scale = 0.97, animate = TAKEOVER_CLOSE } } }
        end
        return ui.stack(layer)
    end

    return overlays
end
