--!strict
-- Meeting mode: the call's window comes to the workspace you're on, Signpost's notices pause,
-- and a small chip says so. Off again, the window goes back. Pure; core.luau keeps the state.
-- Tested by tests/meeting.test.luau.

local bring = require("./bring")
local json = require("./json")

local meeting = {}

-- Call apps looked for first. setup{ meetingApps = { ... } } replaces the list.
meeting.DEFAULT_APPS = {
    "us.zoom.xos",
    "com.microsoft.teams2",
    "com.microsoft.teams",
    "com.cisco.webexmeetingsapp",
    "Cisco-Systems.Spark",
    "com.apple.FaceTime",
}

local function usable(w: any): boolean
    return not w.minimized and not w.scratchpad and not w.appHidden
end

-- Case folding for ASCII only: string.lower would mangle UTF-8 bytes in OmniWM's locale.
local function lowerAscii(s: string): string
    return (string.gsub(s, "[A-Z]", string.lower))
end

-- Title words of a call in progress: Zoom's "Zoom Meeting", Teams' "Meeting with …" and
-- "Call with … | Microsoft Teams", a webinar. An app's home window (Zoom Workplace, Teams'
-- "Chat | Microsoft Teams" or "Calls | …") has none of them.
local LIVE_WORDS = { "meeting", "call with", "| call", "call |", "webinar" }
function meeting.looksLive(w: any): boolean
    local title = lowerAscii(if type(w.title) == "string" then w.title else "")
    for _, word in LIVE_WORDS do
        if string.find(title, word, 1, true) then return true end
    end
    return false
end

-- The call's window, best first:
-- 1. the focused window, if it belongs to a call app;
-- 2. a call app's window whose title looks like a call in progress (looksLive);
-- 3. the focused window, so a call in a browser tab works by focusing it first;
-- 4. any call app's window.
-- So an idle Teams or Zoom window elsewhere doesn't win over the Meet tab you're looking at.
function meeting.find(e: any, apps: { string }): any?
    local set: { [string]: boolean } = {}
    for _, id in apps do set[lowerAscii(id)] = true end
    local function isCall(w: any): boolean
        return w.bundleId ~= nil and set[lowerAscii(w.bundleId)] == true and usable(w)
    end
    local focused = bring.row(e, e.windowId)
    if focused and isCall(focused) then return focused end
    local first = nil
    for _, w in e.windows or {} do
        if isCall(w) then
            if meeting.looksLive(w) then return w end
            first = first or w
        end
    end
    return focused or first
end

export type Started = { id: string, from: string?, dispatches: { bring.Dispatch } }

-- Starting: bring the window here if it is elsewhere; `from` remembers where it was.
function meeting.start(e: any, w: any): Started
    local ws = bring.focusedWorkspace(e)
    if not ws or w.workspace == ws.name then
        return { id = w.id, from = nil, dispatches = {} }
    end
    local plan = bring.plan(e, w.id)
    return { id = w.id, from = if plan then w.workspace else nil, dispatches = plan or {} }
end

-- Whether workspace `name` exists in `e` (a context that read "workspaces"); nil when `e`
-- doesn't say.
local function workspaceExists(e: any?, name: string): boolean?
    if not e or type(e.workspaces) ~= "table" or #e.workspaces == 0 then return nil end
    for _, ws in e.workspaces do
        if ws.name == name then return true end
    end
    return false
end

-- Stopping: send the window back to where it came from, if it is still open and was moved.
-- When that workspace is gone the window stays where it is, and the second result says so.
function meeting.stop(e: any, id: string, from: string?): ({ bring.Dispatch }, string?)
    local w = bring.row(e, id)
    if not w or not from or w.workspace == from then return {}, nil end
    if workspaceExists(e, from) == false then
        return {}, "workspace " .. from .. " is gone; the call stays where it is"
    end
    return { { "window", "move-to-workspace", id, from } }, nil
end

export type Saved = { id: string, from: string?, bundle: string?, chip: string, gone: string? }

-- A meeting saved before a reload ({ id, from?, bundle?, chip }), checked; nil when there's
-- none, it doesn't look right, or `e` (a context that read "windows") no longer has its window.
-- A `from` workspace that no longer exists is dropped (the call will stay put) and `gone` says so.
function meeting.restore(saved: any, e: any?): Saved?
    if type(saved) ~= "table" or type(saved.id) ~= "string" or type(saved.chip) ~= "string" then return nil end
    if e and type(e.windows) == "table" and not bring.row(e, saved.id) then return nil end
    local from = if type(saved.from) == "string" then saved.from else nil
    local gone = nil
    if from and workspaceExists(e, from) == false then
        gone = "workspace " .. from .. " is gone; the call will stay where it is"
        from = nil
    end
    local bundle = if type(saved.bundle) == "string" then saved.bundle else nil
    return { id = saved.id, from = from, bundle = bundle, chip = saved.chip, gone = gone }
end

-- The window to carry on with when the call's window `gone` closed: another usable window of
-- the same app whose title looks like a call (Zoom and Teams close the pre-join window and
-- open the meeting's). The app's home window doesn't count, or hanging up in Zoom or Teams
-- would never end meeting mode.
function meeting.successor(e: any, bundle: string?, gone: string?): any?
    if not bundle then return nil end
    local want = lowerAscii(bundle)
    for _, w in e.windows or {} do
        if w.id ~= gone and type(w.bundleId) == "string" and lowerAscii(w.bundleId) == want
            and usable(w) and meeting.looksLive(w) then
            return w
        end
    end
    return nil
end

-- The chip's trigger payload.
function meeting.chip(w: any, display: string?): string
    local t: { [string]: string } = { app = w.app or w.bundleId or "Call" }
    if w.bundleId then t.bundle = w.bundleId end
    if display then t.display = display end
    return json.encode(t)
end

return meeting
