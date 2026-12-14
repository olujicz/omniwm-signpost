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
local INSTALLED = "0.8.0"
local function render(vars: any): any
    return button.render({ data = { vars = vars } }, fake.ui, omniwm, nil, INSTALLED)
end

local none = render({})
check("up to date: nothing", none.w == 0 and none.h == 0 and none.onClick == nil)
check("junk version: nothing", render({ ["signpost.updateAvailable"] = "soon" }).w == 0)
check("pre-release: nothing", render({ ["signpost.updateAvailable"] = "0.9.0-beta" }).w == 0)
check("installed version: nothing", render({ ["signpost.updateAvailable"] = INSTALLED }).w == 0
    and render({ ["signpost.updateAvailable"] = "v" .. INSTALLED }).w == 0)
-- An install that broke off (signpost.install): a button that finishes it.
local repair = render({ ["signpost.install"] = "broken " .. INSTALLED })
check("broken install: a repair button", repair.key == "update" and string.find(repair.help, "broke off", 1, true) ~= nil, repair.help)
check("broken install of another version: nothing", render({ ["signpost.install"] = "broken 0.1.0" }).w == 0)
check("complete install: nothing", render({ ["signpost.install"] = "complete " .. INSTALLED }).w == 0)
check("repair: any version when the installed one isn't known", button.repair({ ["signpost.install"] = "broken 0.1.0" }, nil))
-- Versions start over with tag releases: any other well-formed version is an update.
check("lower version after a restart: a button", render({ ["signpost.updateAvailable"] = "0.1.0" }).key == "update")
check("available: differs from the installed one", button.available({ ["signpost.updateAvailable"] = "0.1.0" }, INSTALLED) == "0.1.0"
    and button.available({ ["signpost.updateAvailable"] = INSTALLED }, INSTALLED) == nil)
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
local styled = button.render({ data = { vars = { ["signpost.updateAvailable"] = "0.7.0" }, bar = { style = { height = 40 } } } }, fake.ui, omniwm, look, INSTALLED)
check("look: the style's bar item", used.bar ~= nil and used.glyph.name == "arrow.down.circle" and styled.onClick ~= nil)
check("look: a centered square", styled.w == 32 and styled.h == 32 and styled[1].align == "center" and styled[1].w == 32, styled.w)
check("same command as the config half", button.COMMAND == require("../config/signpost/core").UPDATE_COMMAND)

if failures > 0 then error(failures .. " test(s) failed") end
print("ok: update-button")
