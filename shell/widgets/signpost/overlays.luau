--!nonstrict
-- The column map: niri workspaces, shown briefly when the focused column changes (shell var
-- signpost.columnMap = "off" turns it off).
-- `deps` = { ui, omniwm, json }: OmniShell's globals in init.luau, fakes in tests.

local message = require("./message")
local context = require("./context")
local colors = require("./colors")
local columnmap = require("./columnmap")
local liquid = require("./liquid")
local placement = require("./placement")

return function(deps)
    local ui, omniwm = deps.ui, deps.omniwm
    local overlays = {}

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
        local dx, dy = placement.offset(pos, message.noticeTop(island.menuBar), gap + 18)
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

    return overlays
end
