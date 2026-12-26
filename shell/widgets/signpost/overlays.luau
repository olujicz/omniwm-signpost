--!nonstrict
-- The column map: niri workspaces, shown briefly when the focused column changes (shell var
-- signpost.columnMap = "off" turns it off).
-- `deps` = { ui, omniwm, json }: OmniShell's globals in init.luau, fakes in tests.

local shared = require("./shared")
local context = require("./context")
local colors = require("./colors")
local columnmap = require("./columnmap")
local liquid = require("./liquid")

return function(deps)
    local ui, omniwm = deps.ui, deps.omniwm
    local overlays = {}

    local MAP_SECONDS = 1.3
    -- How far above the Dock the map sits.
    local BOTTOM_GAP = 18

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
            or not shared.showsFocused(context.navWorkspace(island), context.focusedWorkspace(ctx))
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
        local width, height = island.size.w, island.size.h
        -- The map's width: 9 of padding on each side, the segments and the gaps between them. The
        -- lit segment takes the pixel that centering may need.
        local w = 18 + 5 * (m.count - 1)
        for i = 1, m.count do
            w += columnmap.width(m, i)
        end
        local mapW = shared.snapped(w, width, C.hairline)
        local row = { key = "segments", h = 6, gap = 5, align = "center" }
        for i = 1, m.count do
            local lit = i == m.focused
            -- A tabbed column (several windows) gets a faint outline; other on-screen columns are
            -- half lit (only with Visible Containers on).
            row[#row + 1] = ui.box{ key = "c" .. i, w = columnmap.width(m, i) + (if lit then mapW - w else 0), h = 6, radius = 3,
                fill = if lit then C.segment elseif columnmap.inView(m, i) then C.segmentView else C.segmentDim,
                border = if m.tabs[i] > 1 and not lit then C.segmentTabs else nil, borderWidth = 1,
                animate = MOTION, decorative = true }
        end
        local pill = { key = "pill", align = "bottom", dy = context.usableBottom(island) - height - BOTTOM_GAP, decorative = true,
            appear = { opacity = 0, dy = 6, animate = MOTION },
            exit = { opacity = 0, animate = 0.2 } }
        if C.style.liquidBlur then
            return ui.stack{ key = "columnMap", w = width, h = height, align = "bottom",
                liquid(pill, mapW, 24, 12, colors.liquidLook(C, C.glass, C.style.liquidBlur), ui.stack, { align = "center", decorative = true, ui.row(row) }, ui) }
        end
        -- The solid style: an opaque card with an outline and a soft shadow.
        pill.pad, pill.radius, pill.fill = 9, 12, C.overlay
        pill.border, pill.borderWidth = C.overlayBorder, 1
        pill.shadow, pill.shadowRadius, pill.shadowOffset = C.shadow, 10, { x = 0, y = 3 }
        pill[1] = ui.row(row)
        return ui.stack{ key = "columnMap", w = width, h = height, align = "bottom", ui.stack(pill) }
    end

    return overlays
end
