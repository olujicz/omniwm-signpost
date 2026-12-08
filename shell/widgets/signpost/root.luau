--!nonstrict
-- The Signpost island: puts its layers together (render) and takes its triggers (trigger).
-- init.luau hands it OmniShell's globals; tests hand it fakes (tests/root.test.luau).
--   deps = { ui, omniwm, json }

local message = require("./message")
local colors = require("./colors")
local context = require("./context")
local noticelayer = require("./noticelayer")
local overlaysModule = require("./overlays")
local sheetlayer = require("./sheetlayer")
local alertlayer = require("./alertlayer")
local updates = require("./updates")
local components = require("./components")
local componentAlerts = require("./componentalerts")

return function(deps)
    local ui, omniwm, json = deps.ui, deps.omniwm, deps.json
    local notices = noticelayer(deps)
    local overlays = overlaysModule(deps)
    local alerts = alertlayer(deps)
    -- Escape answers an alert before it reaches the sheet under it.
    local sheet = sheetlayer(deps, { escape = alerts.escape })
    local checker = updates.checker(deps, notices.present)
    local alertsFromComponents = componentAlerts(deps, notices.present)
    local root = {}

    function root.trigger(ctx, event)
        if event.source == "host" then return end
        if event.name == "toggle" then
            -- OmniShell's island toggle (`shell toggle signpost`, the island shortcut), with the
            -- display it is for: the cheat sheet there.
            local display = if type(event.value) == "string" and event.value ~= "" then event.value else nil
            sheet.command(ctx, if display then "toggle " .. display else "toggle")
        elseif event.name == "show" then
            notices.show(ctx, event.value or "")
        elseif event.name == "look" then
            local look = event.value or ""
            if message.isLook(look) then
                omniwm.store.set("look", look)
                ctx.state.look = look
            elseif message.RETIRED[look] then
                omniwm.store.set("look", "")
                ctx.state.look = ""
                omniwm.log("signpost: the " .. look .. " look was removed; notices use the default look")
            else
                omniwm.log("signpost: unknown look: " .. look)
            end
        elseif event.name == "style" then
            local style = event.value or ""
            if colors.isStyle(style) then
                omniwm.store.set("style", style)
                ctx.state.style = style
            else
                omniwm.log("signpost: unknown style: " .. style)
            end
        elseif event.name == "alert" then
            alerts.trigger(ctx, event.value)
        elseif event.name == "hide" then
            notices.hide(ctx)
        elseif event.name == "sheet" then
            sheet.command(ctx, event.value)
        elseif event.name == "meeting" then
            local value = event.value or "off"
            if value == "off" then
                ctx.state.meeting = nil
            else
                -- json.decode returns nil and the reason for bad JSON; pcall covers a decoder that throws.
                local ok, data, err = pcall(json.decode, value)
                if ok and type(data) == "table" then
                    ctx.state.meeting = data
                else
                    omniwm.log("signpost: meeting chip: " .. tostring(if ok then err or "not a JSON object" else data))
                end
            end
        elseif event.name == "mode" then
            -- The first word; older setups sent a display after it, which no one needs.
            ctx.state.mode = string.match(event.value or "", "^([^ \t]+)") or "normal"
        end
    end

    function root.render(ctx)
        -- The style the widget keeps ("glass" or "solid"; the `style` trigger sets it).
        local style = context.saved(ctx, omniwm.store, "style")
        local C = colors.pick(ctx.data.vars, if colors.isStyle(style) then style else nil, ctx.data.appearance)
        -- The update check and version match; `tag` goes in the cheat sheet's header.
        local tag = checker.render(ctx)
        local island = ctx.data.island
        if not island then
            return ui.box{ w = 0, h = 0 }
        end
        local width, height = island.size.w, island.size.h
        local layers = { w = width, h = height, align = "center" }
        local mounts = components.mounts(ctx.data.components, ctx.data.catalog)
        alertsFromComponents.render(ctx, mounts)
        local strip = overlays.components(ctx, island, C)
        if strip then layers[#layers + 1] = strip end
        if ctx.state.sheet then
            local top = (island.menuBar or 0)
            layers[#layers + 1] = ui.stack{ key = "sheetLayer", w = width, h = height - top, dy = top / 2, align = "center",
                sheet.render(ctx, width, height - top, C, tag) }
        end
        local map = overlays.columnMap(ctx, island, C)
        if map then layers[#layers + 1] = map end
        local chip = overlays.meeting(ctx, island, C)
        if chip then layers[#layers + 1] = chip end
        -- Notices keep drawing above the sheet, and under the meeting chip when it shows.
        local notice = notices.render(ctx, island, C,
            if chip then { h = overlays.CHIP_H, align = overlays.meetingPosition(ctx).align } else nil)
        if notice then layers[#layers + 1] = notice end
        -- Full-screen component takeovers (such as Pomodoro's break screen) cover the display;
        -- urgent Signpost alerts still sit above them.
        local takeover = overlays.takeover(ctx, island, mounts)
        if takeover then layers[#layers + 1] = takeover end
        -- An alert sits above everything else.
        local card = alerts.render(ctx, island, C)
        if card then layers[#layers + 1] = card end
        return ui.stack(layers)
    end

    return root
end
