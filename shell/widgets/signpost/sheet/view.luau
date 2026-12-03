--!nonstrict
-- The cheat sheet panel (in the Signpost island). Pure layout: init.luau owns the
-- state and passes handlers in `env`.
--   env = { w, h, query, inputKey, focus?, layout?, runs?, returnID?, onChange, onCancel, onKey, onOutside, onRun }
--   focus: title of the card for the keyboard mode that is on; it goes first, highlighted.
--   layout: the focused workspace's layout when keys for the other one are dimmed (header tag).
--   runs: rows with a command (run.luau) are clickable; returnID marks the row Return runs.

local entries = require("./entries")
local layout = require("./layout")
local run = require("./run")

local view = {}

local colors = require("../colors")
-- Set by view.render from env.colors for the tree being built.
local C = colors.themed

local function cap(text: string, key: string)
    local label = if text == "Hyper" then "✦" else text
    return ui.box{ key = key, h = 20, pad = 5, radius = 5, fill = C.cap, center = true,
        ui.text{ text = label, size = 12, weight = "semibold", color = if text == "Hyper" then C.hyper else C.text } }
end

-- Key caps for modifiers plus key ("1–9" and "H/J/K/L" stay one cap).
local function caps(modifiers, key: string?, prefix: string)
    local row = { key = prefix, gap = 3 }
    for i, m in modifiers do
        row[#row + 1] = cap(m, prefix .. "m" .. i)
    end
    if key and key ~= "" then
        row[#row + 1] = cap(key, prefix .. "k")
    end
    return ui.row(row)
end

-- What a line does when clicked: nil, or { command, id } with the env it runs through.
type Click = { command: string, id: string, env: any }

-- The click for action `id`, when the sheet runs actions and the line isn't dimmed.
local function clickFor(env, id: string?, dim: boolean?): Click?
    if not env.runs or dim then return nil end
    local command = run.command(id)
    return if command then { command = command, id = id :: string, env = env } else nil
end

-- A clickable line gets a hover fill; the one Return runs is tinted and ends in a ↩ cap.
local function decorate(props, click: Click?)
    if not click then return props end
    local env = click.env
    local command = click.command
    props.radius = 6
    props.cursor = "pointer"
    props.hover = C.hover
    props.help = command
    props.onClick = function(ctx) env.onRun(ctx, command) end
    if env.returnID == click.id then
        props.fill = colors.alpha(C.hyper, "1f")
        props[#props + 1] = ui.box{ key = "return", h = 18, pad = 5, radius = 5, fill = colors.alpha(C.hyper, "33"), center = true,
            ui.text{ text = "↩", size = 11, weight = "bold", color = C.hyper } }
    end
    return props
end

-- `dim`: the key only works in the other layout; the whole line fades.
local function line(key: string, keysEl, action: string, indent: number?, muted: boolean?, dim: boolean?, click: Click?)
    return ui.row(decorate({ key = key, gap = 10, align = "leading", opacity = if dim then 0.35 else nil,
        ui.box{ key = "indent", w = indent or 0, h = 1 },
        keysEl,
        ui.text{ key = "action", text = action, size = 12.5, color = if muted then C.muted else C.text, lines = 1 },
    }, click))
end

local function splitKeys(s: string)
    local out = {}
    for token in string.gmatch(s, "[^ ]+") do
        table.insert(out, token)
    end
    return out
end

local function entryLines(entry, i: number, out, env)
    local k = "e" .. i
    if entry.kind == "shortcut" then
        local r = entry.row
        table.insert(out, line(k, caps(r.modifiers, r.key, k .. "c"), r.action, nil, nil, r.inactive,
            clickFor(env, r.actionID, r.inactive)))
        if entry.shifted then
            local s = entry.shifted
            table.insert(out, line(k .. "s", caps(s.modifiers, s.key, k .. "sc"), s.action, 0, true, s.inactive,
                clickFor(env, s.actionID, s.inactive)))
        end
    elseif entry.kind == "pair" then
        local keysEl = ui.row{ key = k .. "c", gap = 3,
            caps(splitKeys(entry.modifiers), nil, k .. "cm"),
            cap(entry.next, k .. "n"),
            ui.text{ text = "/", size = 11, color = C.muted },
            cap(entry.previous, k .. "p") }
        table.insert(out, line(k, keysEl, entry.action, nil, nil, entry.inactive))
    elseif entry.kind == "family" then
        local head = ui.row{ key = k .. "c", gap = 3, caps(splitKeys(entry.modifiers), nil, k .. "cm"),
            if entry.modifiers ~= "" then ui.text{ text = "+", size = 11, color = C.muted } else nil }
        table.insert(out, line(k, head, entry.name, nil, nil, entry.inactive))
        for j, m in entry.members do
            table.insert(out, line(k .. "m" .. j, caps(m.modifiers, m.key, k .. "m" .. j .. "c"), m.action, 14, nil, m.inactive,
                clickFor(env, m.actionID, m.inactive)))
        end
    end
end

-- `active`: the card for the keyboard mode that is on (accent border, "on now" beside the title).
local function card(title: string, lines, key: string, w: number, active: boolean?)
    local head = ui.row{ key = "title", gap = 8, align = "leading",
        ui.text{ key = "text", text = title, size = 13, weight = "bold", color = C.hyper },
        if active then ui.text{ key = "on", text = "on now", size = 11, weight = "semibold", color = colors.alpha(C.hyper, "cc") } else nil }
    local col = { key = key, w = w, gap = 6, pad = 14, radius = 14, center = false,
        fill = if active then colors.alpha(C.hyper, "14") else C.card,
        border = if active then colors.alpha(C.hyper, "99") else C.cardBorder, borderWidth = if active then 1.5 else 1,
        head }
    for _, l in lines do
        col[#col + 1] = l
    end
    return ui.column(col)
end

local ICON = 18
local ICON_STEP = 22

local function icon(app: string, key: string)
    return ui.icon{ key = key, app = app, w = ICON, h = ICON, placeholder = "app.dashed", help = app }
end

-- App icons in rows that fit `width`, each row indented by `indent`; appended to `out`.
local function iconRows(apps, width: number, indent: number, key: string, out)
    local per = math.max(1, math.floor((width - indent) / ICON_STEP))
    local rows = {}
    for j, app in apps do
        local r = rows[#rows]
        if (j - 1) % per == 0 then
            r = { key = key .. j, gap = ICON_STEP - ICON, align = "leading", ui.box{ key = "indent", w = indent, h = 1 } }
            rows[#rows + 1] = r
        end
        r[#r + 1] = icon(app, "a" .. j)
    end
    for _, r in rows do
        table.insert(out, ui.row(r))
    end
end

local function workspacesCard(model, w: number, env)
    local inner = w - 24
    local lines = {}
    for i, ws in model.workspaces do
        local head = { key = "w" .. i, gap = 8, align = "leading",
            cap(ws.name, "name"),
            ui.text{ key = "label", text = if ws.displayName ~= "" then ws.displayName else "Workspace " .. ws.name,
                size = 12.5, color = C.text, lines = 1 } }
        if ws.display ~= "" then
            head[#head + 1] = ui.text{ key = "display", text = ws.display, size = 11, color = C.muted, lines = 1 }
        end
        local inlineFit = math.floor((inner - 190) / ICON_STEP)
        local command = if env.runs then run.workspace(ws.name) else nil
        local click = if command then { command = command, id = "workspace:" .. ws.name, env = env } else nil
        if #ws.apps <= inlineFit then
            for j, app in ws.apps do
                head[#head + 1] = icon(app, "a" .. j)
            end
            table.insert(lines, ui.row(decorate(head, click)))
        else
            table.insert(lines, ui.row(decorate(head, click)))
            iconRows(ws.apps, inner, 30, "w" .. i .. "i", lines)
        end
    end
    if #model.floating > 0 then
        -- Without workspace rows the card is just this list, under its own title.
        if #model.workspaces > 0 then
            table.insert(lines, ui.text{ key = "floating", text = "Always floating", size = 12.5, color = C.muted, align = "leading" })
        end
        iconRows(model.floating, inner, 0, "f", lines)
    end
    local title = if #model.workspaces > 0 then "Workspaces" else "Always floating"
    return card(title, lines, "card-workspaces", w), #lines
end

function view.render(model, env)
    C = env.colors or colors.themed
    local narrow = env.w < 1440
    local panelW = math.floor(env.w * (if narrow then 0.95 else 0.75))
    local panelH = math.floor(env.h * 0.94)
    local columns = if narrow then 2 else 3
    local colW = math.floor((panelW - 40 - (columns - 1) * 14) / columns)

    -- Cards in group order, Workspaces last; layout.columns balances the column heights.
    local cards, sizes = {}, {}
    for g, group in model.groups do
        local lines = {}
        for i, entry in entries.make(group.rows) do
            entryLines(entry, i, lines, env)
        end
        -- The active mode's card goes first, so it lands top left.
        local active = env.focus ~= nil and group.title == env.focus
        local at = if active then 1 else #cards + 1
        table.insert(cards, at, card(group.title, lines, "card" .. g .. group.title, colW, active))
        table.insert(sizes, at, #lines + 2)
    end
    if #model.workspaces > 0 or #model.floating > 0 then
        local el, rows = workspacesCard(model, colW, env)
        table.insert(cards, el)
        table.insert(sizes, rows + 2)
    end
    local cols = {}
    for c = 1, columns do
        cols[c] = { key = "col" .. c, gap = 14, w = colW, center = false }
    end
    for i, c in layout.columns(sizes, columns) do
        local col = cols[c]
        col[#col + 1] = cards[i]
    end

    local body
    if #model.groups == 0 and #model.workspaces == 0 and #model.floating == 0 then
        body = ui.text{ key = "empty", text = if env.query ~= "" then "Nothing matches “" .. env.query .. "”"
            else "No cheat-sheet data yet", size = 14, color = C.muted }
    else
        local row = { key = "cols", gap = 14, center = false }
        for c = 1, columns do
            row[#row + 1] = ui.column(cols[c])
        end
        body = ui.row(row)
    end

    -- Search: one rounded field with the glass inside, no system focus ring; Hyper as a badge.
    local search = ui.row{ key = "search", h = 40, gap = 10, pad = 12, radius = 12, grow = 1,
        fill = C.field, border = C.fieldBorder, borderWidth = 1,
        ui.symbol{ key = "glass", name = "magnifyingglass", size = 14, weight = "medium", color = C.muted },
        ui.input{ key = env.inputKey, placeholder = if env.runs then "Search shortcuts, keys or apps · click or ↩ to run" else "Search shortcuts, keys or apps",
            -- multiline: the editor behind it draws no system focus ring (the one-line field
            -- does, and the shell can't turn it off). A typed Return is removed by init.luau,
            -- which remounts the field with `text` (the shell applies it only when not editing).
            text = env.query, multiline = true, wrap = false, focus = true, focusRing = false,
            size = 15, color = C.text, grow = 1, h = 24,
            onChange = env.onChange, onCancel = env.onCancel },
        ui.box{ key = "esc", h = 20, pad = 6, radius = 5, fill = C.esc, center = true,
            ui.text{ text = "esc", size = 11, weight = "medium", color = C.muted } },
    }
    local hyper = ui.row{ key = "hyper", h = 40, gap = 6, pad = 12, radius = 12, fill = colors.alpha(C.hyper, "1f"),
        ui.text{ text = "✦ Hyper", size = 13, weight = "semibold", color = C.hyper },
        ui.text{ text = model.hyperGlyphs, size = 13, weight = "medium", color = colors.alpha(C.hyper, "cc") } }
    -- The focused workspace's layout, when the sheet dims keys for the other one.
    local layoutTag = if env.layout then ui.row{ key = "layout", h = 40, gap = 6, pad = 12, radius = 12, fill = C.tag,
        ui.symbol{ key = "symbol", name = if env.layout == "dwindle" then "square.split.2x2" else "rectangle.split.3x1",
            size = 13, color = C.muted },
        ui.text{ key = "text", text = env.layout, size = 13, weight = "medium", color = C.muted } } else nil
    local header = ui.row{ key = "header", gap = 10, w = panelW - 40, search, layoutTag, hyper }

    return ui.column{ key = "sheet", w = panelW, maxHeight = panelH, gap = 16, pad = 20, radius = 24,
        align = "center", material = "popover", fill = C.sheet,
        border = C.sheetBorder, borderWidth = 0.5,
        shadow = C.sheetShadow, shadowRadius = 30, shadowOffset = { x = 0, y = 10 },
        appear = { opacity = 0, scale = 0.97, animate = { response = 0.3, bounce = 0.1 } },
        exit = { opacity = 0, scale = 0.98, animate = 0.15 },
        focusable = true, keys = { "escape" }, onKey = env.onKey, onOutsidePress = env.onOutside,
        header,
        ui.column{ key = "scroll", w = panelW - 40, maxHeight = panelH - 90, scroll = true, center = false, body },
    }
end

return view
