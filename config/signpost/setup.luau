-- Signpost for OmniWM: window notices and a keyboard cheat sheet, in one shell widget.
-- In init.luau:
--   require("./signpost/setup")({ notices = true, cheatSheet = true })
--
-- Options (all optional):
--   notices        window notices: tiled <-> floating, Hyper+I for the focused window (default true)
--   cheatSheet     Hyper+/ cheat sheet built from settings.luau (default true)
--   hyper          modifiers for Hyper (default: settings.general.hyperKeyModifiers)
--   settings       the settings table (default: require("../settings"))
--   hide           action ids or bases to leave off the sheet, e.g. { "switchWorkspace" }
--   labels         id -> what the sheet calls it, e.g. { ["toggleOverview"] = "Overview" }
--   showWorkspaces show the Workspaces card (default true)
--   showFloating   show the "Always floating" apps (default true)

local notices = require("./notice")
local cheatsheet = require("./cheatsheet")

export type Options = {
    notices: boolean?,
    cheatSheet: boolean?,
    hyper: string?,
    settings: any?,
    hide: { string }?,
    labels: { [string]: string }?,
    showWorkspaces: boolean?,
    showFloating: boolean?,
}

local WIDGET = "signpost"
local READS = { "windows", "details", "columns", "frames", "monitors", "rules", "workspaces" }
local LOOKS = { "pill", "glass", "banner", "chip", "hud" }

local function show(e: ConfigLookups, id: string?)
    local notice = notices.noticeFor(e, id)
    if notice then
        omniwm.dispatch("shell", "trigger", WIDGET, "show", notice)
    end
end

local function publish(settings: any, extra: any)
    local payload: string = cheatsheet.payload(settings, extra)
    local chunks: { string } = cheatsheet.chunks(payload, 4000)
    for i, chunk in chunks do
        omniwm.dispatch("shell", "set", "signpost.sheet." .. i, chunk)
    end
    omniwm.dispatch("shell", "set", "signpost.sheet.count", tostring(#chunks))
    omniwm.dispatch("shell", "set", "signpost.sheet.version", cheatsheet.version(payload))
end

return function(options: Options?)
    local opts: Options = options or {}
    local useNotices = opts.notices ~= false
    local useSheet = opts.cheatSheet ~= false
    local settings: any = opts.settings or require("../settings")
    local hyper: string = opts.hyper
        or (settings.general and settings.general.hyperKeyModifiers)
        or "Control+Option+Command"

    if useNotices then
        omniwm.on("window.update_state", function(e: ConfigWindowState)
            show(e, e.id)
        end, { reads = READS })
        for _, look in LOOKS do
            omniwm.command("Signpost Look: " .. look:sub(1, 1):upper() .. look:sub(2), function(ctx: ConfigContext)
                omniwm.dispatch("shell", "trigger", WIDGET, "look", look)
                show(ctx, ctx.windowId)
            end, { reads = READS })
        end
    end

    local actions: { [string]: (ctx: ConfigContext) -> () } = {}
    if useNotices then
        actions["signpost.windowState"] = function(ctx: ConfigContext)
            show(ctx, ctx.windowId)
        end
    end
    if useSheet then
        -- The focused display goes along, so the sheet opens there even without a workspace bar.
        actions["signpost.cheatSheet"] = function(ctx: ConfigContext)
            local display: string? = notices.currentDisplay(ctx)
            omniwm.dispatch("shell", "trigger", WIDGET, "sheet", if display then "toggle " .. display else "toggle")
        end
    end

    local listed = {}
    local sheetHotkey: string? = nil
    for _, k in cheatsheet.keys do
        local action = actions[k.id]
        if action then
            omniwm.keymap.set(cheatsheet.chord(hyper, k.key), action, { reads = READS })
            if k.id == "signpost.cheatSheet" then
                sheetHotkey = k.binding
            else
                table.insert(listed, { id = k.id, binding = k.binding })
            end
        end
    end

    if useSheet then
        -- settings.luau as JSON in shell vars signpost.sheet.<n> (a var holds at most 4096
        -- bytes), then count and version; the widget reads them only when the hash matches.
        local extra: { [string]: any } = {
            hotkeys = listed,
            sheetHotkey = sheetHotkey,
            prefs = {
                hide = opts.hide,
                labels = opts.labels,
                showWorkspaces = opts.showWorkspaces,
                showFloating = opts.showFloating,
            },
        }
        -- Spotlight says which of the rules' apps are installed; the rest stay off the sheet.
        -- If it can't tell (no answer, Spotlight off), the sheet shows every app.
        omniwm.timer({ afterSeconds = 1 }, function()
            local query = cheatsheet.spotlightQuery(cheatsheet.appIds(settings))
            if not query then
                publish(settings, extra)
                return
            end
            omniwm.launch({ "/usr/bin/mdfind", "-attr", "kMDItemCFBundleIdentifier", query }, function(result: ConfigLaunchResult)
                if result.status == "exited" and result.code == 0 and not result.stdoutTruncated then
                    extra.installed = cheatsheet.installedFrom(result.stdout)
                else
                    omniwm.log("signpost: couldn't ask Spotlight for installed apps (" .. result.status .. ")")
                end
                publish(settings, extra)
            end)
        end)
    end
end
