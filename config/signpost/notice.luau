--!strict
-- Float/tile notices for the Signpost island widget (shell/widgets/signpost).
-- Pure helpers used by setup.luau; tested by tests/notice.test.luau.

local json = require("./json")
local cheatsheet = require("./cheatsheet")
local bring = require("./bring")

local notices = {}

-- "2" and "display:2" name the same display; window rows use the first, bars the second.
local function displayId(id: any): string
    local s = tostring(id)
    return if string.sub(s, 1, 8) == "display:" then s else "display:" .. s
end

notices.displayId = displayId

-- The display OmniWM calls current ("display:N"), from a context that read "monitors".
function notices.currentDisplay(e: any): string?
    for _, m in e.monitors or {} do
        if m.current then return displayId(m.id) end
    end
    return nil
end

-- Why a window is in its current mode, plus the workspace it is on. `own`: the change was your
-- own toggle, so "you toggled it" is left out (you know); just where the window is.
function notices.describe(e: any, w: any, own: boolean?): string
    local parts: { string } = {}
    if w.floating then
        if w.scratchpad then
            table.insert(parts, "scratchpad " .. tostring(w.scratchpadSlot or ""))
        elseif w.manualOverride == "force-float" then
            if not own then table.insert(parts, "you toggled it") end
        else
            local all, some = cheatsheet.floatRules(e.rules)
            table.insert(parts, if all[w.bundleId] then "app rule"
                elseif some[w.bundleId] then "app rule (some windows) or OmniWM's guess"
                else "OmniWM's guess")
        end
    elseif w.column then
        local columns = 0
        for _, o in e.windows or {} do
            if o.workspace == w.workspace and o.column and not o.floating then
                columns = math.max(columns, o.column)
            end
        end
        table.insert(parts, "column " .. w.column .. " of " .. columns)
    end
    for _, ws in e.workspaces or {} do
        if ws.name == w.workspace then
            table.insert(parts, if type(ws.displayName) == "string" and ws.displayName ~= "" then ws.displayName else ws.name)
            break
        end
    end
    return table.concat(parts, " · ")
end

-- The manual float/tile override on window `id` ("force-float", "force-tile"), if any.
function notices.manualOverride(e: any, id: string?): string?
    local w = bring.row(e, id)
    return if w then w.manualOverride else nil
end

-- Whether a float/tile change is your own toggle (Hyper+F, palette, CLI): toggling sets a manual
-- override, toggling again clears it. `previous` is the override seen before this change.
function notices.ownToggle(previous: string?, now: string?): boolean
    return now ~= nil or previous ~= nil
end

-- "Hyper+3" -> "✦ 3", as the sheet writes Hyper.
local function keyText(binding: string): string
    local rest = string.match(binding, "^Hyper%+(.+)$")
    return if rest then "✦ " .. rest else binding
end

-- A notice for a new window that opened on a workspace no display shows (window.open event,
-- read "windows", "workspaces", "monitors"), or nil. It shows on the display you're on and
-- names the key that switches there, if settings.luau has one.
-- `bringBinding` ("Hyper+G"): the key that brings the window here, also named when set.
function notices.openedElsewhere(e: any, settings: any, bringBinding: string?): string?
    local w = bring.row(e, e.id)
    if w and w.scratchpad then return nil end
    local ws: any = nil
    for _, row in e.workspaces or {} do
        if (e.workspaceId and row.id == e.workspaceId) or (e.workspaceName and row.name == e.workspaceName) then
            ws = row
            break
        end
    end
    -- Only a workspace known to be off screen: when the read has no `visible` (no "details"),
    -- saying nothing beats a notice for every window you open.
    if not ws or ws.visible ~= false then return nil end
    local notice: { [string]: string | number } = {
        title = "Opened on " .. (if ws.displayName and ws.displayName ~= "" then ws.displayName else ws.name),
        text = (w and (w.app or w.bundleId)) or "A window",
        symbol = "arrow.up.forward.app",
        accent = "blue",
        seconds = 3,
    }
    local bundle = (w and w.bundleId) or e.bundleId
    if bundle then notice.bundle = bundle end
    local n = tonumber(ws.name)
    if n then
        for _, h in settings.hotkeys or {} do
            if h.id == "switchWorkspace." .. (n - 1) and type(h.binding) == "string"
                and h.binding ~= "" and h.binding ~= "Unassigned" then
                notice.detail = keyText(h.binding) .. " to go there"
                break
            end
        end
    end
    -- Both keys: the short form, so the line fits the notice.
    if bringBinding then
        local go = notice.detail
        notice.detail = if type(go) == "string"
            then string.gsub(go, " to go there$", " go there") .. " · " .. keyText(bringBinding) .. " bring here"
            else keyText(bringBinding) .. " to bring it here"
    end
    local display = notices.currentDisplay(e)
    if display then notice.display = display end
    return json.encode(notice)
end

-- A window.open event rebuilt from a later read (`ctx`, with core.OPEN_READS): the window
-- `opened` ({ id, bundleId }) on the workspace its row names now, since a rule may have moved
-- it. Nil when the window is gone.
function notices.reopened(ctx: any, opened: any): any?
    local w = bring.row(ctx, opened.id)
    if not w then return nil end
    return { id = opened.id, bundleId = opened.bundleId, workspaceName = w.workspace,
        windows = ctx.windows, workspaces = ctx.workspaces, monitors = ctx.monitors }
end

-- The notice for window `id`, or nil when the event has no such window. `own`: see describe.
function notices.noticeFor(e: any, id: string?, own: boolean?): string?
    if not id or not e.windows then return nil end
    local w = bring.row(e, id)
    if not w then return nil end
    local notice: { [string]: string | number } = {
        title = if w.floating then "Floating" else "Tiled",
        text = w.app or w.bundleId or "Window",
        detail = notices.describe(e, w, own),
        symbol = if w.floating then "macwindow.on.rectangle" else "rectangle.split.3x1",
        accent = if w.floating then "amber" else "blue",
    }
    if w.bundleId then notice.bundle = w.bundleId end
    -- The monitor id, not its name: names repeat on identical monitors (the widget matches bar.monitorId).
    -- Window rows give the bare number ("2"); bar.monitorId is "display:2".
    if w.monitor then notice.display = displayId(w.monitor) end
    -- Window position in the display's top-left points, for a notice at the window.
    -- OmniWM frames are Cocoa global (y up); the island draws from the display's top-left.
    local f = w.frame
    for _, m in e.monitors or {} do
        local mf = m.frame
        if f and mf and w.monitor and displayId(m.id) == displayId(w.monitor) then
            notice.windowX = f.x - mf.x
            notice.windowY = (mf.y + mf.height) - (f.y + f.height)
            notice.windowW = f.width
            notice.windowH = f.height
            break
        end
    end
    return json.encode(notice)
end

return notices
