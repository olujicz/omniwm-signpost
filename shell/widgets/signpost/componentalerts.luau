--!nonstrict
-- Island components' alerts as Signpost notices. A component's activity (component.luau's
-- `activity`) may carry `alert = { id = "…", title = "…", text = "…", symbol = "…", accent = "…" }`;
-- each new id shows one notice on the focused display, titled by the component when the alert
-- has no title (OmniWM's lake timer sends only an id). The last id shown per component is saved,
-- so a reload doesn't show it again. Tested by tests/root.test.luau.
--   deps = { omniwm }; present(ctx, notice) = noticelayer.present

local message = require("./message")
local components = require("./components")

local KEY = "componentAlerts"
local SECONDS = 8

return function(deps, present)
    local omniwm = deps.omniwm
    local seen = nil -- component id -> the alert id last shown; from the store on first use
    local asked = {} -- "<component>@<display>" -> the alert id this display was asked to show
    local alerts = {}

    local function activityOf(id: string): any
        local comps = omniwm.components
        if not comps or not comps.activity then return nil end
        local ok, activity = pcall(comps.activity, id)
        if not ok or type(activity) ~= "table" then return nil end
        return activity
    end

    -- Called on every render with the shown components (components.mounts). Not from inside
    -- render: each display tries once a moment later, and only the focused one takes it.
    function alerts.render(ctx, list)
        local island = ctx.data.island
        if not island then return end
        for _, m in list do
            local activity = activityOf(m.id)
            if not activity or type(activity.alert) ~= "table" then continue end
            -- Skip the small toast when Signpost is already showing the component's full-screen overlay.
            if m.overlay and components.wantsOverlay(activity) then continue end
            local alert = activity.alert
            if type(alert.id) ~= "string" and type(alert.id) ~= "number" then continue end
            local alertId = tostring(alert.id)
            if seen == nil then
                local stored = omniwm.store.get(KEY)
                seen = if type(stored) == "table" then table.clone(stored) else {}
            end
            local key = m.id .. "@" .. tostring(island.display)
            if seen[m.id] == alertId or asked[key] == alertId then continue end
            local notice, err = message.check({
                title = if type(alert.title) == "string" and alert.title ~= "" then alert.title else m.title,
                text = if type(alert.text) == "string" then alert.text else nil,
                symbol = if type(alert.symbol) == "string" then alert.symbol else "bell.fill",
                accent = alert.accent, seconds = SECONDS })
            asked[key] = alertId
            if not notice then
                omniwm.log("signpost: alert from " .. m.id .. ": " .. tostring(err))
                continue
            end
            local id = m.id
            local timer = omniwm.after(0.5, function()
                if seen[id] == alertId then return end
                local now = ctx.data and ctx.data.island
                if now ~= nil and now.visible ~= false and present(ctx, notice) then
                    seen[id] = alertId
                    omniwm.store.set(KEY, seen)
                end
            end)
            if not timer then asked[key] = nil end
        end
    end

    return alerts
end
