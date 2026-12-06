-- Run: tests/run.sh (or: luau tests/update-button.test.luau)
-- The signpost-update bar widget (shell/widgets/signpost-update/button.luau) with fake globals.
local fake = require("./fakeshell")
local button = require("../shell/widgets/signpost-update/button")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local omniwm = fake.omniwm()
local function render(vars: any): any
    return button.render({ data = { vars = vars } }, fake.ui, omniwm)
end

local none = render({})
check("up to date: nothing", none.w == 0 and none.h == 0 and none.onClick == nil)
check("junk version: nothing", render({ ["signpost.updateAvailable"] = "soon" }).w == 0)
local b = render({ ["signpost.updateAvailable"] = "0.7.0" })
check("newer: a button", b.key == "update" and b.w == button.SIZE and b.cursor == "pointer")
check("newer: says which", string.find(b.help, "0.7.0", 1, true) ~= nil)
check("newer: arrow", fake.find(b, function(n) return n.kind == "symbol" end).name == "arrow.down.circle")
b.onClick()
check("click: runs the update", omniwm.invoked[1] == "Signpost: Update", omniwm.invoked[1])
-- With the style's look library: its bar item, with the same click.
local used = {}
local look = {
    scale = function() return 1 end,
    barGlyph = function(_ctx, props) used.glyph = props; return fake.ui.symbol(props) end,
    bar = function(_ctx, props) used.bar = props; return fake.ui.box(props) end,
}
local styled = button.render({ data = { vars = { ["signpost.updateAvailable"] = "0.7.0" }, bar = { style = { height = 40 } } } }, fake.ui, omniwm, look)
check("look: the style's bar item", used.bar ~= nil and used.glyph.name == "arrow.down.circle" and styled.onClick ~= nil)
check("look: a centered square", styled.w == 32 and styled.h == 32 and styled[1].align == "center" and styled[1].w == 32, styled.w)
check("same command as the config half", button.COMMAND == require("../config/signpost/core").UPDATE_COMMAND)

if failures > 0 then error(failures .. " test(s) failed") end
print("ok: update-button")
