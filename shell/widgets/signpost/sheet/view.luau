--!nonstrict
-- The cheat sheet panel (in the Signpost island). Pure layout: sheetlayer.luau owns the
-- state and passes handlers in `env`.
--   env = { w, h, query, inputKey, focus?, layout?, runs?, returnID?, returnCommand?, colors?, ui?, onChange,
--           onCancel, onKey, onOutside, onRun }
--   ui: the constructors to build with (OmniShell's `ui` when not given; tests pass their own).
--   focus: title of the card for the keyboard mode that is on; it goes first, highlighted.
--   layout: the focused workspace's layout when keys for the other one are dimmed (header tag).
--   tag: { text, symbol, help, accent } from the version match (versionmatch.tag), or nil: a header tag.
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
local HEADER_H = 28
local PANEL_MAX = 1320

local colors = require("../colors")
-- Set by view.render from env.colors and env.ui (OmniShell's `ui`, or a test's constructors) for
-- the tree being built.
local C = colors.themed
local U: any = nil

-- The accent as text and symbols on the sheet (the ✦, the active card's title): in light mode a
-- darker ink of it, so it reads on the light glass. Set by view.render.
local ink = C.hyper

-- Shortcuts are glyphs, as in a macOS menu: SF Pro Medium 13 in the secondary color, no key
-- caps (the macOS 27 kit's menu shortcuts). Hyper is its ✦, grey like ⌃⌥⇧⌘.
local function capLabel(text: string): string
    return if text == "Hyper" then "✦" else text
end

-- A lone punctuation key, with no modifier before it, is spelled out (as Home, End and Esc are):
-- a bare "," or "." at the row's end reads as a speck.
local SPELLED = { [","] = "Comma", ["."] = "Period", [";"] = "Semicolon", ["'"] = "Quote", ["`"] = "Backtick" }
local function keyLabel(modifiers, key: string?): string?
    if key and #modifiers == 0 and SPELLED[key] then return SPELLED[key] end
    return key
end

-- `selected`: the key sits on the accent-filled row that Return runs. `onClick`: the key runs
-- its own action (a pair's next / previous key), so it is a small button.
local function cap(text: string, key: string, selected: boolean?, onClick: any?, help: string?)
    local color = if selected then C.onAccent else C.keys
    if not onClick then
        return U.text{ key = key, text = capLabel(text), size = 13, weight = "medium", color = color }
    end
    -- No padding, so the pair's last key lines up with the other rows' keys.
    return U.box{ key = key, pad = 0, radius = 4, center = true, hover = C.hover, onClick = onClick,
        cursor = "pointer", help = help,
        U.text{ text = capLabel(text), size = 13, weight = "medium", color = color } }
end

-- Estimated widths of the keys (they err wide), so a line's action text can be capped to the
-- room left in its row: text never shrinks to fit on its own.
local CAP_GAP = 2
local function capWidth(text: string): number
    local w = 0
    for _, c in utf8.codes(capLabel(text)) do
        -- Symbols such as ⌘ and arrows are about a full em wide.
        w += if c < 128 then 13 * 0.62 else 14
    end
    return math.ceil(w) + 4
end
local function capsWidth(modifiers, key: string?): number
    key = keyLabel(modifiers, key)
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

-- The keys for modifiers plus key ("1–9" and "H/J/K/L" stay one).
local function caps(modifiers, key: string?, prefix: string, selected: boolean?)
    key = keyLabel(modifiers, key)
    local row = { key = prefix, gap = CAP_GAP }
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

-- Section geometry, as a macOS menu's: rows 24 high with a radius-8 highlight and nothing
-- between them, the label INSET in from the highlight's edge and the keys as far from the other
-- one. Titles in the menu header's style. view.cardHeight adds it up (native glass needs it).
local ROW_PAD, ROW_GAP, ROW_RADIUS, INSET = 2, 0, 8, 8
local LINE_H, HEAD_H = 24, 26

function view.cardHeight(lines: number): number
    return 2 * C.style.cardPad + HEAD_H + ROW_GAP + lines * (ROW_GAP + LINE_H)
end

-- A row across the card's inner width `w`, padded and rounded for its hover fill.
local function rowProps(props: any, w: number): any
    props.w, props.h, props.pad, props.radius = w, LINE_H, ROW_PAD, ROW_RADIUS
    return props
end

-- The return mark's width and the room between a line's parts.
local LINE_GAP, RETURN_W = 10, 21

-- The insets at a row's two ends.
local function lead(w: number?): any
    return U.box{ key = "lead", w = w or INSET, h = 1 }
end
local function finish(props: any): any
    props[#props + 1] = U.box{ key = "trail", w = INSET, h = 1 }
    return props
end

-- A clickable line gets a hover fill; the one Return runs is filled with the accent, like
-- Spotlight's top hit, and ends in a return symbol after its keys.
local function decorate(props, click: Click?)
    if not click then return props end
    local env = click.env
    local command = click.command
    props.cursor = "pointer"
    props.hover = C.hover
    props.help = command
    props.onClick = function(ctx) env.onRun(ctx, command) end
    if not selected(click) then return props end
    props[#props + 1] = U.box{ key = "returnGap", w = LINE_GAP, h = 1 }
    if not C.style.returnFill then
        props.fill = colors.alpha(C.hyper, "1f")
        -- A step up from the fill, short of the return mark's own 33, so the mark stays apart.
        props.hover = colors.alpha(C.hyper, "2b")
        props[#props + 1] = U.box{ key = "return", h = 18, pad = 5, radius = 5, fill = colors.alpha(C.hyper, "33"), center = true,
            U.symbol{ name = "return", size = 11, weight = "bold", color = C.hyper } }
    else
        props.fill = C.hyper
        props.hover = C.hyper
        props[#props + 1] = U.box{ key = "return", h = 18, pad = 5, radius = 5, center = true,
            fill = colors.alpha(C.onAccent, "33"),
            U.symbol{ name = "return", size = 11, weight = "semibold", color = C.onAccent } }
    end
    return props
end

-- The room a line's action text has: the row's `width` less its padding and insets, the keys
-- with the gap before them, and the return mark (with its gap) on the row Return runs.
local function actionWidth(width: number, keysW: number, click: Click?, indent: number): number
    local used = 2 * ROW_PAD + 2 * INSET + indent + LINE_GAP + keysW + (if selected(click) then LINE_GAP + RETURN_W else 0)
    return math.max(40, width - used)
end

-- A menu-style line: the action at the leading edge, its keys at the trailing one. `dim`: the
-- key only works in the other layout; the whole line fades. `width`: the card's inner width;
-- `keysW`: the keys' estimated width; `indent`: a family member's indent past the inset.
local function line(key: string, keysEl, action: string, dim: boolean?, click: Click?, width: number, keysW: number,
    indent: number?)
    local color = if filled(click) then C.onAccent else C.text
    local props = rowProps({ key = key, align = "leading", opacity = if dim then 0.52 else nil }, width)
    props[#props + 1] = lead(INSET + (indent or 0))
    props[#props + 1] = U.text{ key = "action", text = action, size = 13, weight = "medium", color = color, lines = 1,
        maxWidth = actionWidth(width, keysW, click, indent or 0) }
    props[#props + 1] = U.box{ key = "spacer", grow = 1, h = 1 }
    props[#props + 1] = keysEl
    return U.row(finish(decorate(props, click)))
end

local function splitKeys(s: string)
    local out = {}
    for token in string.gmatch(s, "[^ ]+") do
        table.insert(out, token)
    end
    return out
end

local function pairWidth(entry): number
    return capsWidth(splitKeys(entry.modifiers), nil) + capWidth(entry.next) + capWidth(entry.previous)
        + message.estimateWidth("/", 13) + 3 * CAP_GAP
end

-- A family member's indent under its sub-heading.
local MEMBER_INDENT = 12

-- A family sub-heading's drop from the top of its line, so it reads with the rows below it.
local HEADING_DROP = 7

-- "windows" -> "Windows" (ASCII; a member's action after its family's name is lower case).
local function capitalize(s: string): string
    return (string.gsub(s, "^[a-z]", function(c) return string.char(string.byte(c) - 32) end))
end

-- A sub-heading in the sidebar section header's style (Bold 11, secondary), one line high.
local function subheading(key: string, text: string, width: number, dim: boolean?)
    return U.column{ key = key, w = width, h = LINE_H, center = false, opacity = if dim then 0.52 else nil,
        U.box{ key = "above", w = 1, h = HEADING_DROP },
        U.row{ key = "label", pad = ROW_PAD, align = "leading", lead(),
            U.text{ key = "heading", text = text, size = 11, weight = "bold", color = C.muted,
                lines = 1, maxWidth = math.max(40, width - 2 * (ROW_PAD + INSET)) } } }
end

-- `width`: the card's inner width, for each line's action text.
local function entryLines(entry, i: number, out, env, width: number)
    local k = "e" .. i
    if entry.kind == "shortcut" then
        local r = entry.row
        local click = clickFor(env, r.actionID, r.inactive)
        table.insert(out, line(k, caps(r.modifiers, r.key, k .. "c", filled(click)), r.action, r.inactive, click,
            width, capsWidth(r.modifiers, r.key)))
        if entry.shifted then
            local s = entry.shifted
            local shiftClick = clickFor(env, s.actionID, s.inactive)
            table.insert(out, line(k .. "s", caps(s.modifiers, s.key, k .. "sc", filled(shiftClick)), s.action,
                s.inactive, shiftClick, width, capsWidth(s.modifiers, s.key)))
        end
    elseif entry.kind == "pair" then
        -- The line runs the next action (or the previous one when Return picked it); each key
        -- runs its own.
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
        local keysEl = U.row{ key = k .. "c", gap = CAP_GAP,
            caps(splitKeys(entry.modifiers), nil, k .. "cm", sel),
            cap(entry.next, k .. "n", sel, nextRun, nextHelp),
            U.text{ text = "/", size = 13, weight = "medium", color = if sel then C.onAccent else C.keys },
            cap(entry.previous, k .. "p", sel, previousRun, previousHelp) }
        table.insert(out, line(k, keysEl, entry.action, entry.inactive, click, width, pairWidth(entry)))
    elseif entry.kind == "family" then
        -- A sub-heading over its members, which carry the full chord and are indented under it, so
        -- the rows after the family don't read as part of it.
        local mods = splitKeys(entry.modifiers)
        table.insert(out, subheading(k, entry.name, width, entry.inactive))
        for j, m in entry.members do
            local click = clickFor(env, m.actionID, m.inactive)
            local all = table.move(m.modifiers, 1, #m.modifiers, #mods + 1, table.clone(mods))
            table.insert(out, line(k .. "m" .. j, caps(all, m.key, k .. "m" .. j .. "c", filled(click)), capitalize(m.action),
                m.inactive, click, width, capsWidth(all, m.key), MEMBER_INDENT))
        end
    end
end

-- A hairline across the text in a row of width `w` (a menu separator stops at the text);
-- `outer`: padding outside that row (a card's, for a separator between cards).
local function divider(key: string, w: number, outer: number?)
    local edge = (outer or 0) + ROW_PAD + INSET
    return U.row{ key = key, w = w, h = colors.HAIRLINE, align = "leading",
        U.box{ key = "lead", w = edge, h = colors.HAIRLINE },
        U.box{ key = "line", w = w - 2 * edge, h = colors.HAIRLINE, fill = C.cardBorder } }
end

-- A section: its title in the menu header's style (Bold 13, secondary) over its rows. On glass it
-- has no box of its own (whitespace sets it apart); the solid style outlines it. `active`: the
-- card for the keyboard mode that is on (accent title and tint, "On now" beside the title).
local function card(title: string, lines, key: string, w: number, active: boolean?)
    local S = C.style
    local inner = w - 2 * S.cardPad
    local head = U.row{ key = "title", w = inner, h = HEAD_H, pad = ROW_PAD, align = "leading", lead(),
        U.text{ key = "text", text = title, size = 13, weight = "bold",
            color = if active or S.accentTitles then ink else C.muted },
        if active then U.box{ key = "onGap", w = 8, h = 1 } else nil,
        if active then U.text{ key = "on", text = "On now", size = 11, weight = "semibold", color = colors.alpha(ink, "cc") } else nil }
    local col = { key = key, w = w, gap = ROW_GAP, pad = S.cardPad, radius = S.cardRadius, center = false,
        fill = if active then colors.alpha(C.hyper, "14") else C.card,
        border = if not S.cardOutline then nil elseif active then colors.alpha(C.hyper, "99") else C.cardBorder,
        borderWidth = if not S.cardOutline then nil elseif active then S.activeBorder else S.cardBorderWidth,
        head }
    for _, l in lines do
        col[#col + 1] = l
    end
    return U.column(col)
end

local ICON = 18
local ICON_GAP = 4
local ICON_STEP = ICON + ICON_GAP

local function icon(app: string, key: string)
    return U.icon{ key = key, app = app, w = ICON, h = ICON, placeholder = "app.dashed", help = app }
end

-- App icons in rows that fit `width`, each row's first icon `indent` from the row's padding;
-- appended to `out`. Spread evenly over the rows they need, so none is left with a few strays.
local function iconRows(apps, width: number, indent: number, key: string, out)
    local fit = math.max(1, math.floor((width - 2 * ROW_PAD - indent - INSET + ICON_GAP) / ICON_STEP))
    local per = math.ceil(#apps / math.ceil(#apps / fit))
    local rows = {}
    for j, app in apps do
        local r = rows[#rows]
        if (j - 1) % per == 0 then
            r = rowProps({ key = key .. j, gap = ICON_GAP, align = "leading" }, width)
            r[#r + 1] = U.box{ key = "indent", w = indent - ICON_GAP, h = 1 }
            rows[#rows + 1] = r
        end
        r[#r + 1] = icon(app, "a" .. j)
    end
    for _, r in rows do
        table.insert(out, U.row(r))
    end
end

-- A workspace row: its number, label and display tag in slots as wide as the card's widest,
-- so every row's apps start at one column after them (APPS_GAP on); apps that don't fit go on
-- rows below, from that same column.
local LABEL_MAX, DISPLAY_MAX = 120, 90
local WS_GAP, APPS_GAP = 8, 12
local NUM_W = 14

local function workspacesCard(model, w: number, env)
    local inner = w - 2 * C.style.cardPad
    local lines = {}
    local function labelOf(ws): string
        return if ws.displayName ~= "" then ws.displayName else "Workspace " .. ws.name
    end
    -- An emoji is about 20 wide at 13 pt (with room to spare, so it isn't cut to "…"), more than message.estimateWidth allows; variation
    -- selectors and joiners draw nothing.
    local function labelWidth(s: string): number
        local ascii, wide = "", 0
        for _, c in utf8.codes(s) do
            if c < 128 then ascii ..= utf8.char(c)
            elseif c ~= 0xFE0F and c ~= 0x200D then wide += 22 end
        end
        return math.ceil(message.estimateWidth(ascii, 13) + wide)
    end
    local labelW, displayW = 0, 0
    for _, ws in model.workspaces do
        labelW = math.max(labelW, math.min(LABEL_MAX, labelWidth(labelOf(ws))))
        if ws.display ~= "" then
            displayW = math.max(displayW, math.min(DISPLAY_MAX, message.estimateWidth(ws.display, 11)))
        end
    end
    -- Where the apps start, from the row's padding.
    local appsAt = INSET + NUM_W + WS_GAP + labelW + (if displayW > 0 then WS_GAP + displayW else 0) + APPS_GAP
    for i, ws in model.workspaces do
        local command = if env.runs then run.workspace(ws.name) else nil
        local click = if command then { command = command, id = "workspace:" .. ws.name, env = env } else nil
        local sel = filled(click)
        local head = rowProps({ key = "w" .. i, align = "leading", lead(),
            U.row{ key = "num", w = NUM_W, align = "leading",
                U.text{ key = "name", text = ws.name, size = 13, weight = "medium", color = if sel then C.onAccent else C.keys } },
            U.box{ key = "numGap", w = WS_GAP, h = 1 },
            U.row{ key = "labelSlot", w = labelW, align = "leading",
                U.text{ key = "label", text = labelOf(ws), size = 13, weight = "medium", color = if sel then C.onAccent else C.text,
                    lines = 1, maxWidth = labelW } } }, inner)
        if displayW > 0 then
            head[#head + 1] = U.box{ key = "displayGap", w = WS_GAP, h = 1 }
            head[#head + 1] = U.row{ key = "displaySlot", w = displayW, align = "leading",
                U.text{ key = "display", text = ws.display, size = 11,
                    color = if sel then C.onAccent else C.keys, lines = 1, maxWidth = displayW } }
        end
        -- The apps go on the row when they fit before its trailing inset (and the return mark on
        -- the row Return runs); else on rows below.
        local room = inner - 2 * ROW_PAD - appsAt - INSET - (if selected(click) then LINE_GAP + RETURN_W else 0)
        local fits = #ws.apps * ICON_STEP - ICON_GAP <= room
        if fits and #ws.apps > 0 then
            head[#head + 1] = U.box{ key = "appsGap", w = APPS_GAP, h = 1 }
            local apps = { key = "apps", gap = ICON_GAP }
            for j, app in ws.apps do
                apps[#apps + 1] = icon(app, "a" .. j)
            end
            head[#head + 1] = U.row(apps)
        end
        head[#head + 1] = U.box{ key = "wsSpacer", grow = 1, h = 1 }
        table.insert(lines, U.row(finish(decorate(head, click))))
        if not fits then
            iconRows(ws.apps, inner, appsAt, "w" .. i .. "i", lines)
        end
    end
    if #model.floating > 0 then
        -- Without workspace rows the card is just this list, under its own title; with them, a
        -- sub-heading like the Tools card's families sets it apart.
        if #model.workspaces > 0 then
            table.insert(lines, subheading("floating", "Always floating", inner))
        end
        iconRows(model.floating, inner, INSET, "f", lines)
    end
    local title = if #model.workspaces > 0 then "Workspaces" else "Always floating"
    return card(title, lines, "card-workspaces", w), #lines
end

function view.render(model, env)
    C = env.colors or colors.themed
    U = env.ui or ui
    ink = colors.accentText(C, "blue", message.ACCENTS.blue.hex, C.hyper)
    local narrow = env.w < 1440
    -- At most PANEL_MAX wide, so a short action isn't far from its keys.
    local panelW = math.min(PANEL_MAX, math.floor(env.w * (if narrow then 0.95 else 0.75)))
    local panelH = math.floor(env.h * 0.94)
    local columns = if narrow then 2 else 3
    local S = C.style
    local inner = panelW - 2 * S.sheetPad
    local colW = math.floor((inner - (columns - 1) * S.colGap) / columns)

    -- Cards in group order, Workspaces last; layout.columns balances the column heights.
    local cards, sizes = {}, {}
    local firstCards = 0
    for g, group in model.groups do
        local lines = {}
        local list = entries.make(group.rows)
        for i, entry in list do
            entryLines(entry, i, lines, env, colW - 2 * S.cardPad)
        end
        -- The active mode's cards ("Window mode" and "Window mode: sizing") go first, in order,
        -- so they land top left.
        local active = env.focus ~= nil and string.sub(group.title, 1, #env.focus) == env.focus
        local at = if active then firstCards + 1 else #cards + 1
        if active then firstCards += 1 end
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
        -- Without card boxes, a menu's separator between sections (inset to the text).
        if #col > 0 and not S.cardOutline then
            col[#col + 1] = divider("sep" .. i, colW, S.cardPad)
            heights[c] += S.gap + colors.HAIRLINE
        end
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
        local row = { key = "cols", gap = S.colGap, center = false }
        for c = 1, columns do
            row[#row + 1] = U.column(cols[c])
        end
        body = U.row(row)
    end

    -- Search: one field with the glass inside, no system focus ring. Sized as the macOS 27 UI
    -- Kit's Large search field: 28 high, SF Pro 13, the magnifying glass 10 in, a 1 pt edge, and
    -- a clear button only while there is text (Escape clears it too, then closes the sheet),
    -- 4 in from the field's round end: concentric (14 = 10 + 4).
    local search = U.row{ key = "search", h = HEADER_H, pad = 2, radius = S.fieldRadius, grow = 1,
        fill = C.field, border = C.fieldBorder, borderWidth = 1,
        U.box{ key = "lead", w = 8, h = 1 },
        U.symbol{ key = "glass", name = "magnifyingglass", size = 13, weight = "medium", color = C.muted, w = 16 },
        U.box{ key = "mid", w = 6, h = 1 },
        U.input{ key = env.inputKey, placeholder = "Search shortcuts, keys or apps",
            -- multiline: the editor behind it draws no system focus ring (the one-line field
            -- does, and the shell can't turn it off). A typed Return is removed by sheetlayer.luau,
            -- which remounts the field with `text` (the shell applies it only when not editing).
            text = env.query, multiline = true, wrap = false, focus = true, focusRing = false,
            size = 13, color = C.text, grow = 1, h = 24, -- shorter shows the editor's scroller
            onChange = env.onChange, onCancel = env.onCancel },
        if env.query ~= "" then U.box{ key = "clearGap", w = 4, h = 1 } else nil,
        if env.query ~= "" then U.box{ key = "clear", h = 20, w = 20, radius = 10, center = true,
            cursor = "pointer", help = "Clear (Esc)", onClick = env.onCancel,
            U.symbol{ name = "xmark.circle.fill", size = 13, color = C.muted } } else nil,
        U.box{ key = "trail", w = 2, h = 1 },
    }
    -- Plain labels, not capsules: they aren't buttons, so they don't wear a control's chrome. The
    -- ✦ grey, as in the rows it explains; it ends where the last column's keys do.
    local hyper = U.row{ key = "hyper", h = HEADER_H, gap = 6, pad = 6,
        U.text{ text = "✦", size = 13, weight = "medium", color = C.keys },
        U.text{ text = "Hyper", size = 13, weight = "medium", color = C.text },
        U.text{ text = model.hyperGlyphs, size = 13, weight = "medium", color = C.keys },
        U.box{ key = "trail", w = S.cardPad + ROW_PAD + INSET - 6 - 6, h = 1 } }
    -- The focused workspace's layout, when the sheet dims keys for the other one.
    local layoutTag = if env.layout then U.row{ key = "layout", h = HEADER_H, gap = 6, pad = 6,
        U.symbol{ key = "symbol", name = if env.layout == "dwindle" then "square.split.2x2" else "rectangle.split.3x1",
            size = 13, color = C.muted },
        U.text{ key = "text", text = env.layout, size = 13, weight = "medium", color = C.muted } } else nil
    -- Halves from different versions (versionmatch.luau); its help says what to run.
    local versionTag = nil
    if env.tag then
        -- The notice accent: its system color in light mode (C.accents), its dark hex otherwise.
        local accent = message.ACCENTS[env.tag.accent]
        local color = (C.accents and C.accents[env.tag.accent]) or (accent and accent.hex) or C.hyper
        -- As text on the sheet, darker in light mode so it reads.
        if accent then color = colors.accentText(C, env.tag.accent, accent.hex, color) end
        versionTag = U.row{ key = "version", h = HEADER_H, gap = 6, pad = 10, radius = S.fieldRadius,
            fill = colors.alpha(color, "1f"), border = C.fieldBorder, borderWidth = colors.HAIRLINE, help = env.tag.help,
            U.symbol{ key = "symbol", name = env.tag.symbol, size = 13, weight = "medium", color = color },
            U.text{ key = "text", text = env.tag.text, size = 13, weight = "semibold", color = color } }
    end
    local header = U.row{ key = "header", gap = 10, w = inner, search, versionTag, layoutTag, hyper }

    local appear = { opacity = 0, scale = 0.97, animate = { response = 0.3, bounce = S.sheetBounce } }
    local exit = { opacity = 0, scale = 0.98, animate = 0.15 }
    -- Native glass needs the sheet's height: the tallest column, or the scroll area's limit.
    local contentH = if empty then EMPTY_H else math.max(table.unpack(heights))
    -- When it scrolls, a gutter after the last card, so its bottom edge can scroll into view.
    local gutter = if contentH > scrollH then U.box{ key = "gutter", w = 1, h = S.sheetPad } else nil
    if S.sheetBlur then
        local h = 2 * S.sheetPad + HEADER_H + S.sheetGap + math.min(contentH, scrollH)
        local look = colors.liquidLook(C, C.sheet, S.sheetBlur)
        look.shadow, look.shadowRadius, look.shadowOffset = C.sheetShadow, 28, { x = 0, y = S.sheetShadowY }
        -- Room for that shadow: its radius plus its drop, so the glass body doesn't clip it.
        look.margin = 44
        return liquid({ key = "sheet", appear = appear, exit = exit }, panelW, h, S.sheetRadius, look, U.column,
            { gap = S.sheetGap, pad = S.sheetPad, center = false, radius = S.sheetRadius,
                focusable = true, keys = { "escape" }, onKey = env.onKey, onOutsidePress = env.onOutside,
                header,
                U.column{ key = "scroll", w = inner, maxHeight = scrollH, scroll = true, center = false, body, gutter } }, U)
    end
    return frost(U.column, { key = "sheet", w = panelW, maxHeight = panelH, gap = S.sheetGap, pad = S.sheetPad,
        radius = S.sheetRadius, material = S.sheetMaterial, fill = C.sheet,
        border = C.sheetBorder, borderWidth = colors.HAIRLINE,
        shadow = C.sheetShadow, shadowRadius = S.sheetShadowRadius, shadowOffset = { x = 0, y = S.sheetShadowY },
        appear = appear, exit = exit,
        focusable = true, keys = { "escape" }, onKey = env.onKey, onOutsidePress = env.onOutside,
        header,
        U.column{ key = "scroll", w = inner, maxHeight = scrollH, scroll = true,
            center = false, body, gutter },
    }, S.blur, U.stack)
end

return view
