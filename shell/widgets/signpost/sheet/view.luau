--!nonstrict
-- The cheat sheet panel (in the Signpost island). Pure layout: sheetlayer.luau owns the
-- state and passes handlers in `env`.
--   env = { w, h, query, inputKey, focus?, layout?, runs?, returnID?, returnCommand?, colors?, ui?, onChange,
--           onCancel, onKey, onOutside, onRun }
--   ui: the constructors to build with (OmniShell's `ui` when not given; tests pass their own).
--   focus: title of the card for the keyboard mode that is on; it goes first, highlighted.
--   layout: the focused workspace's layout when keys for the other one are dimmed (header tag).
--   tag: { text, symbol, help, accent, command? } from the update check (updates.tag), or nil: a
--   header tag; onTag runs its command when clicked.
--   runs: rows with a command (run.luau) are clickable; returnID marks the row Return runs, and
--   returnCommand is what it runs (a series row has no command of its own: Return picks a member).

local entries = require("./entries")
local layout = require("./layout")
local run = require("./run")
local frost = require("../frost")
local liquid = require("../liquid")
local message = require("../message")

local view = {}

-- The header row's height: the search field and the tags beside it.
local HEADER_H = 36

local colors = require("../colors")
-- Set by view.render from env.colors and env.ui (OmniShell's `ui`, or a test's constructors) for
-- the tree being built.
local C = colors.themed
local U: any = nil

-- `selected`: the cap sits on the accent-filled row that Return runs. `onClick`: the cap runs
-- its own action (a pair's next / previous key).
local function cap(text: string, key: string, selected: boolean?, onClick: any?, help: string?)
    local label = if text == "Hyper" then "✦" else text
    local color = if selected then C.onAccent elseif text == "Hyper" then C.hyper else C.text
    return U.box{ key = key, h = 20, pad = 5, radius = 5, center = true,
        fill = if selected then colors.alpha(C.onAccent, "33") else C.cap,
        onClick = onClick, cursor = if onClick then "pointer" else nil, help = help,
        U.text{ text = label, size = 12, weight = "semibold", color = color } }
end

-- Estimated widths of the key caps (message.estimateWidth errs wide), so a line's action text
-- can be capped to the room left in its card: text never shrinks to fit on its own.
local CAP_GAP = 3
local function capWidth(text: string): number
    return message.estimateWidth(if text == "Hyper" then "✦" else text, 12, "semibold") + 10
end
local function capsWidth(modifiers, key: string?): number
    local w, n = 0, 0
    for _, m in modifiers do
        w += capWidth(m)
        n += 1
    end
    if key and key ~= "" then
        w += capWidth(key)
        n += 1
    end
    return w + math.max(0, n - 1) * CAP_GAP
end

-- Key caps for modifiers plus key ("1–9" and "H/J/K/L" stay one cap).
local function caps(modifiers, key: string?, prefix: string, selected: boolean?)
    local row = { key = prefix, gap = 3 }
    for i, m in modifiers do
        row[#row + 1] = cap(m, prefix .. "m" .. i, selected)
    end
    if key and key ~= "" then
        row[#row + 1] = cap(key, prefix .. "k", selected)
    end
    return U.row(row)
end

-- What a line does when clicked: nil, or { command, id } with the env it runs through.
type Click = { command: string, id: string, env: any }

-- The click for action `id`, when the sheet runs actions and the line isn't dimmed. The row
-- Return runs takes Return's command, so a series row it picked is marked and clickable too.
local function clickFor(env, id: string?, dim: boolean?): Click?
    if not env.runs or dim then return nil end
    local command = if id ~= nil and id == env.returnID and env.returnCommand then env.returnCommand
        else run.command(id)
    return if command then { command = command, id = id :: string, env = env } else nil
end

-- Whether `click` is the row Return runs and the style fills it with the accent (its text and
-- caps then switch to the accent's foreground).
local function selected(click: Click?): boolean
    return click ~= nil and click.env.returnID == click.id
end
local function filled(click: Click?): boolean
    return selected(click) and C.style.returnFill
end

-- A clickable line gets a hover fill; the one Return runs is filled with the accent, like
-- Spotlight's top hit, and ends in a return symbol.
local function decorate(props, click: Click?)
    if not click then return props end
    local env = click.env
    local command = click.command
    props.radius = 6
    props.cursor = "pointer"
    props.hover = C.hover
    props.help = command
    props.onClick = function(ctx) env.onRun(ctx, command) end
    if selected(click) and not C.style.returnFill then
        props.fill = colors.alpha(C.hyper, "1f")
        -- A step up from the fill, short of the return mark's own 33, so the mark stays apart.
        props.hover = colors.alpha(C.hyper, "2b")
        props[#props + 1] = U.box{ key = "return", h = 18, pad = 5, radius = 5, fill = colors.alpha(C.hyper, "33"), center = true,
            U.symbol{ name = "return", size = 11, weight = "bold", color = C.hyper } }
    elseif selected(click) then
        props.fill = C.hyper
        props.hover = C.hyper
        props[#props + 1] = U.box{ key = "return", h = 18, pad = 5, radius = 5, center = true,
            fill = colors.alpha(C.onAccent, "33"),
            U.symbol{ name = "return", size = 11, weight = "semibold", color = C.onAccent } }
    end
    return props
end

-- The room a line's parts take besides its action text: the indent box and the keys, a 10 pt
-- gap after each, and the return mark (with its gap) on the row Return runs.
local LINE_GAP, RETURN_W = 10, 21
local function actionWidth(width: number, indent: number?, keysW: number, click: Click?): number
    local used = (indent or 0) + LINE_GAP + keysW + LINE_GAP
        + (if selected(click) then RETURN_W + LINE_GAP else 0)
    return math.max(40, width - used)
end

-- `dim`: the key only works in the other layout; the whole line fades. `width`: the card's
-- inner width; `keysW`: the keys' estimated width.
local function line(key: string, keysEl, action: string, indent: number?, dim: boolean?, click: Click?,
    width: number, keysW: number)
    local color = if filled(click) then C.onAccent else C.text
    return U.row(decorate({ key = key, gap = LINE_GAP, align = "leading", opacity = if dim then 0.35 else nil,
        U.box{ key = "indent", w = indent or 0, h = 1 },
        keysEl,
        U.text{ key = "action", text = action, size = 13, color = color, lines = 1,
            maxWidth = actionWidth(width, indent, keysW, click) },
    }, click))
end

local function splitKeys(s: string)
    local out = {}
    for token in string.gmatch(s, "[^ ]+") do
        table.insert(out, token)
    end
    return out
end

-- `width`: the card's inner width, for each line's action text.
local function entryLines(entry, i: number, out, env, width: number)
    local k = "e" .. i
    if entry.kind == "shortcut" then
        local r = entry.row
        local click = clickFor(env, r.actionID, r.inactive)
        table.insert(out, line(k, caps(r.modifiers, r.key, k .. "c", filled(click)), r.action, nil, r.inactive, click,
            width, capsWidth(r.modifiers, r.key)))
        if entry.shifted then
            local s = entry.shifted
            local shiftClick = clickFor(env, s.actionID, s.inactive)
            table.insert(out, line(k .. "s", caps(s.modifiers, s.key, k .. "sc", filled(shiftClick)), s.action, 0,
                s.inactive, shiftClick, width, capsWidth(s.modifiers, s.key)))
        end
    elseif entry.kind == "pair" then
        -- The line runs the next action (or the previous one when Return picked it); each key
        -- cap runs its own.
        local nextClick = clickFor(env, entry.nextID, entry.nextInactive)
        local previousClick = clickFor(env, entry.previousID, entry.previousInactive)
        local click = if selected(previousClick) then previousClick else nextClick or previousClick
        local sel = filled(click)
        local function capClick(c: Click?)
            if not c then return nil, nil end
            local command = c.command
            return function(ctx) env.onRun(ctx, command) end, command
        end
        local nextRun, nextHelp = capClick(nextClick)
        local previousRun, previousHelp = capClick(previousClick)
        local keysEl = U.row{ key = k .. "c", gap = 3,
            caps(splitKeys(entry.modifiers), nil, k .. "cm", sel),
            cap(entry.next, k .. "n", sel, nextRun, nextHelp),
            U.text{ text = "/", size = 11, color = if sel then C.onAccent else C.muted },
            cap(entry.previous, k .. "p", sel, previousRun, previousHelp) }
        local mods = splitKeys(entry.modifiers)
        local keysW = capsWidth(mods, nil) + capWidth(entry.next) + capWidth(entry.previous)
            + message.estimateWidth("/", 11) + 3 * CAP_GAP
        table.insert(out, line(k, keysEl, entry.action, nil, entry.inactive, click, width, keysW))
    elseif entry.kind == "family" then
        local head = U.row{ key = k .. "c", gap = 3, caps(splitKeys(entry.modifiers), nil, k .. "cm"),
            if entry.modifiers ~= "" then U.text{ text = "+", size = 11, color = C.muted } else nil }
        local headW = capsWidth(splitKeys(entry.modifiers), nil)
            + (if entry.modifiers ~= "" then CAP_GAP + message.estimateWidth("+", 11) else 0)
        table.insert(out, line(k, head, entry.name, nil, entry.inactive, nil, width, headW))
        for j, m in entry.members do
            local click = clickFor(env, m.actionID, m.inactive)
            table.insert(out, line(k .. "m" .. j, caps(m.modifiers, m.key, k .. "m" .. j .. "c", filled(click)), m.action,
                14, m.inactive, click, width, capsWidth(m.modifiers, m.key)))
        end
    end
end

-- A card's height for `lines` lines: padding, the title, and each line (20 high) with its gap.
local LINE_H, CARD_PAD, TITLE_H = 20, 14, 16
function view.cardHeight(lines: number): number
    return 2 * CARD_PAD + TITLE_H + lines * (LINE_H + 6)
end

-- `active`: the card for the keyboard mode that is on (accent border, "on now" beside the title).
local function card(title: string, lines, key: string, w: number, active: boolean?)
    local head = U.row{ key = "title", gap = 8, align = "leading",
        U.text{ key = "text", text = title, size = 13, weight = "bold", color = if active or C.style.accentTitles then C.hyper else C.text },
        if active then U.text{ key = "on", text = "On now", size = 11, weight = "semibold", color = colors.alpha(C.hyper, "cc") } else nil }
    local col = { key = key, w = w, gap = 6, pad = CARD_PAD, radius = C.style.cardRadius, center = false,
        fill = if active then colors.alpha(C.hyper, "14") else C.card,
        border = if active then colors.alpha(C.hyper, "99") elseif C.style.cardOutline then C.cardBorder else nil,
        borderWidth = if active then C.style.activeBorder elseif C.style.cardOutline then 1 else nil,
        head }
    for _, l in lines do
        col[#col + 1] = l
    end
    return U.column(col)
end

local ICON = 18
local ICON_STEP = 22

local function icon(app: string, key: string)
    return U.icon{ key = key, app = app, w = ICON, h = ICON, placeholder = "app.dashed", help = app }
end

-- App icons in rows that fit `width`, each row indented by `indent`; appended to `out`.
local function iconRows(apps, width: number, indent: number, key: string, out)
    local per = math.max(1, math.floor((width - indent) / ICON_STEP))
    local rows = {}
    for j, app in apps do
        local r = rows[#rows]
        if (j - 1) % per == 0 then
            r = { key = key .. j, gap = ICON_STEP - ICON, align = "leading", U.box{ key = "indent", w = indent, h = 1 } }
            rows[#rows + 1] = r
        end
        r[#r + 1] = icon(app, "a" .. j)
    end
    for _, r in rows do
        table.insert(out, U.row(r))
    end
end

-- A workspace row's display tag is at most this wide; its label takes the rest.
local DISPLAY_MAX = 90
local WS_GAP = 8

local function workspacesCard(model, w: number, env)
    local inner = w - 2 * CARD_PAD
    local lines = {}
    for i, ws in model.workspaces do
        local command = if env.runs then run.workspace(ws.name) else nil
        local click = if command then { command = command, id = "workspace:" .. ws.name, env = env } else nil
        local sel = filled(click)
        local label = if ws.displayName ~= "" then ws.displayName else "Workspace " .. ws.name
        -- The room for the label and display tag (estimated, as for the shortcut lines): the
        -- row's width less the name cap, the gaps and the return mark on the row Return runs.
        local displayW = if ws.display ~= "" then math.min(DISPLAY_MAX, message.estimateWidth(ws.display, 11)) else 0
        local fixed = capWidth(ws.name) + (if selected(click) then WS_GAP + RETURN_W else 0)
            + (if ws.display ~= "" then WS_GAP + displayW else 0)
        local labelW = math.max(40, inner - fixed - WS_GAP)
        local head = { key = "w" .. i, gap = WS_GAP, align = "leading",
            cap(ws.name, "name", sel),
            U.text{ key = "label", text = label, size = 13, color = if sel then C.onAccent else C.text, lines = 1,
                maxWidth = labelW } }
        if ws.display ~= "" then
            head[#head + 1] = U.text{ key = "display", text = ws.display, size = 11,
                color = if sel then C.onAccent else C.muted, lines = 1, maxWidth = displayW }
        end
        -- The apps go on the row when they fit beside the label as drawn; else on rows below.
        local used = fixed + WS_GAP + math.min(labelW, message.estimateWidth(label, 13))
        if used + #ws.apps * (ICON + WS_GAP) <= inner then
            for j, app in ws.apps do
                head[#head + 1] = icon(app, "a" .. j)
            end
            table.insert(lines, U.row(decorate(head, click)))
        else
            table.insert(lines, U.row(decorate(head, click)))
            iconRows(ws.apps, inner, 30, "w" .. i .. "i", lines)
        end
    end
    if #model.floating > 0 then
        -- Without workspace rows the card is just this list, under its own title.
        if #model.workspaces > 0 then
            table.insert(lines, U.text{ key = "floating", text = "Always floating", size = 13, color = C.muted, align = "leading" })
        end
        iconRows(model.floating, inner, 0, "f", lines)
    end
    local title = if #model.workspaces > 0 then "Workspaces" else "Always floating"
    return card(title, lines, "card-workspaces", w), #lines
end

function view.render(model, env)
    C = env.colors or colors.themed
    U = env.ui or ui
    local narrow = env.w < 1440
    local panelW = math.floor(env.w * (if narrow then 0.95 else 0.75))
    local panelH = math.floor(env.h * 0.94)
    local columns = if narrow then 2 else 3
    local S = C.style
    local inner = panelW - 2 * S.sheetPad
    local colW = math.floor((inner - (columns - 1) * S.gap) / columns)

    -- Cards in group order, Workspaces last; layout.columns balances the column heights.
    local cards, sizes = {}, {}
    for g, group in model.groups do
        local lines = {}
        for i, entry in entries.make(group.rows) do
            entryLines(entry, i, lines, env, colW - 2 * CARD_PAD)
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
    local cols, heights = {}, {}
    for c = 1, columns do
        cols[c] = { key = "col" .. c, gap = S.gap, w = colW, center = false }
        heights[c] = -S.gap
    end
    for i, c in layout.columns(sizes, columns) do
        local col = cols[c]
        col[#col + 1] = cards[i]
        heights[c] += S.gap + view.cardHeight(sizes[i] - 2)
    end

    local scrollH = panelH - 2 * S.sheetPad - HEADER_H - S.sheetGap
    local EMPTY_H = 160
    local body
    local empty = #model.groups == 0 and #model.workspaces == 0 and #model.floating == 0
    if empty then
        body = U.stack{ key = "emptyBox", w = inner, h = math.min(EMPTY_H, scrollH), align = "center",
            U.text{ key = "empty", text = if env.query ~= "" then "Nothing matches “" .. env.query .. "”"
                else "No cheat-sheet data yet", size = 15, color = C.muted, lines = 1, maxWidth = inner - 40 } }
    else
        local row = { key = "cols", gap = S.gap, center = false }
        for c = 1, columns do
            row[#row + 1] = U.column(cols[c])
        end
        body = U.row(row)
    end

    -- Search: one field with the glass inside, no system focus ring; Hyper as a badge. Sized as
    -- the macOS 27 UI Kit's XL search field: 36 high, the glass 10 in, text from 34, SF Pro 13.
    local search = U.row{ key = "search", h = HEADER_H, gap = 8, pad = 10, radius = S.fieldRadius, grow = 1,
        fill = C.field, border = C.fieldBorder, borderWidth = 1,
        U.symbol{ key = "glass", name = "magnifyingglass", size = 13, weight = "medium", color = C.muted, w = 16 },
        U.input{ key = env.inputKey, placeholder = if env.runs then "Search shortcuts, keys or apps · click or ↩ to run" else "Search shortcuts, keys or apps",
            -- multiline: the editor behind it draws no system focus ring (the one-line field
            -- does, and the shell can't turn it off). A typed Return is removed by sheetlayer.luau,
            -- which remounts the field with `text` (the shell applies it only when not editing).
            text = env.query, multiline = true, wrap = false, focus = true, focusRing = false,
            size = 13, color = C.text, grow = 1, h = 24, -- shorter shows the editor's scroller
            onChange = env.onChange, onCancel = env.onCancel },
        -- A capsule, like the field's own clear button, so it nests in the field's round end.
        U.box{ key = "esc", h = 20, pad = 7, radius = 10, fill = C.esc, hover = C.cap, center = true,
            cursor = "pointer", help = "Esc clears, then closes", onClick = env.onCancel,
            U.text{ text = "Esc", size = 11, weight = "semibold", color = C.muted } },
    }
    -- Neutral, as the kit's toolbar items on glass are: the label in the text color, the accent
    -- only on the ✦ (as on the key caps), so it doesn't read as a selected control.
    local hyper = U.row{ key = "hyper", h = HEADER_H, gap = 6, pad = 12, radius = S.fieldRadius, fill = C.tag,
        U.text{ text = "✦", size = 13, weight = "semibold", color = C.hyper },
        U.text{ text = "Hyper", size = 13, weight = "medium", color = C.text },
        U.text{ text = model.hyperGlyphs, size = 13, weight = "medium", color = C.muted } }
    -- The focused workspace's layout, when the sheet dims keys for the other one.
    local layoutTag = if env.layout then U.row{ key = "layout", h = HEADER_H, gap = 6, pad = 12, radius = S.fieldRadius, fill = C.tag,
        U.symbol{ key = "symbol", name = if env.layout == "dwindle" then "square.split.2x2" else "rectangle.split.3x1",
            size = 13, color = C.muted },
        U.text{ key = "text", text = env.layout, size = 13, weight = "medium", color = C.muted } } else nil
    -- An update, or halves from different versions (updates.luau); its help says what to run.
    local updateTag = nil
    if env.tag then
        -- The notice accent: its system color in light mode (C.accents), its dark hex otherwise.
        local accent = message.ACCENTS[env.tag.accent]
        local color = (C.accents and C.accents[env.tag.accent]) or (accent and accent.hex) or C.hyper
        -- As text on the sheet, darker in light mode so it reads.
        if accent then color = colors.accentText(C, env.tag.accent, accent.hex, color) end
        updateTag = U.row{ key = "update", h = HEADER_H, gap = 6, pad = 12, radius = S.fieldRadius,
            fill = colors.alpha(color, "1f"), help = env.tag.help,
            onClick = env.onTag, cursor = if env.onTag then "pointer" else nil,
            U.symbol{ key = "symbol", name = env.tag.symbol, size = 13, weight = "medium", color = color },
            U.text{ key = "text", text = env.tag.text, size = 13, weight = "semibold", color = color } }
    end
    local header = U.row{ key = "header", gap = 10, w = inner, search, updateTag, layoutTag, hyper }

    local appear = { opacity = 0, scale = 0.97, animate = { response = 0.3, bounce = S.sheetBounce } }
    local exit = { opacity = 0, scale = 0.98, animate = 0.15 }
    if S.sheetBlur then
        -- Native glass needs the sheet's height: the tallest column, or the scroll area's limit.
        local contentH = if empty then EMPTY_H else math.max(table.unpack(heights))
        local h = 2 * S.sheetPad + HEADER_H + S.sheetGap + math.min(contentH, scrollH)
        local look = colors.liquidLook(C, C.sheet, S.sheetBlur)
        look.shadow, look.shadowRadius, look.shadowOffset = C.sheetShadow, 20, { x = 0, y = S.sheetShadowY }
        return liquid({ key = "sheet", appear = appear, exit = exit }, panelW, h, S.sheetRadius, look, U.column,
            { gap = S.sheetGap, pad = S.sheetPad, center = false, radius = S.sheetRadius,
                focusable = true, keys = { "escape" }, onKey = env.onKey, onOutsidePress = env.onOutside,
                header,
                U.column{ key = "scroll", w = inner, maxHeight = scrollH, scroll = true, center = false, body } }, U)
    end
    return frost(U.column, { key = "sheet", w = panelW, maxHeight = panelH, gap = S.sheetGap, pad = S.sheetPad,
        radius = S.sheetRadius, material = S.sheetMaterial, fill = C.sheet,
        border = C.sheetBorder, borderWidth = colors.HAIRLINE,
        shadow = C.sheetShadow, shadowRadius = S.sheetShadowRadius, shadowOffset = { x = 0, y = S.sheetShadowY },
        appear = appear, exit = exit,
        focusable = true, keys = { "escape" }, onKey = env.onKey, onOutsidePress = env.onOutside,
        header,
        U.column{ key = "scroll", w = inner, maxHeight = scrollH, scroll = true,
            center = false, body },
    }, S.blur, U.stack)
end

return view
