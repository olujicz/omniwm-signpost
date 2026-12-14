--!nonstrict
-- Island components' alerts as Signpost notices. A component's activity (component.luau's
-- `activity`) may carry `alert = { id = "…", title = "…", text = "…", symbol = "…", accent = "…" }`;
-- each new id shows one notice on the focused display, titled by the component when the alert
-- has no title (OmniWM's lake timer sends only an id). The last id shown per component is saved,
-- so a reload doesn't show it again. Tested by tests/root.test.luau.
--   deps = { omniwm }; present(ctx, notice, opts) = noticelayer.present

local message = require("./message")
local context = require("./context")

local KEY = "componentAlerts"
local SECONDS = 8

return function(deps, present)
    local omniwm = deps.omniwm
    local seen = nil -- component id -> the alert id last shown; from the store on first use
    local asked = {} -- "<component>@<display>" -> the alert id this display is trying to show
    local alerts = {}

    local function activityOf(id: string): any
        local comps = omniwm.components
        if not comps or not comps.activity then return nil end
        local ok, activity = pcall(comps.activity, id)
        if not ok or type(activity) ~= "table" then return nil end
        return activity
    end

    -- Called on every render with the shown components (components.mounts). Not from inside
    -- render: each display tries a moment later, and only the focused one takes it. A display
    -- that couldn't show it (not focused, or hidden by a fullscreen app) tries again on its
    -- next render, until one has shown it.
    function alerts.render(ctx, list)
        local island = ctx.data.island
        if not island then return end
        for _, m in list do
            local activity = activityOf(m.id)
            if not activity or type(activity.alert) ~= "table" then continue end
            local alert = activity.alert
            if type(alert.id) ~= "string" and type(alert.id) ~= "number" then continue end
            local alertId = tostring(alert.id)
            if seen == nil then
                local stored = omniwm.store.get(KEY)
                seen = if type(stored) == "table" then table.clone(stored) else {}
            end
            local key = m.id .. "@" .. context.displayKey(ctx)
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
                -- This display's try is over, however it ends: if the alert comes back (a later
                -- notice replaced it), this display may try again, say once it has focus.
                if asked[key] == alertId then asked[key] = nil end
                if seen[id] == alertId then return end
                local now = ctx.data and ctx.data.island
                local before = seen[id]
                -- Polite: it waits while another notice is up. Replaced before its time, it
                -- isn't seen: taken back, and tried again on a later render.
                local function undo()
                    if seen[id] ~= alertId then return end
                    seen[id] = before
                    omniwm.store.set(KEY, seen)
                end
                if now ~= nil and now.visible ~= false and present(ctx, notice, { polite = true, onReplaced = undo }) then
                    seen[id] = alertId
                    omniwm.store.set(KEY, seen)
                end
            end)
            if not timer then asked[key] = nil end
        end
    end

    return alerts
end
