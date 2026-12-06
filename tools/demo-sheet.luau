-- Prints cheat-sheet shell vars for the README's screenshots: your own keys from settings.luau,
-- but made-up workspaces and apps, so the images don't show your setup. One "name<TAB>value"
-- line per var. tools/screenshots.sh runs it from a folder holding copies of settings.luau,
-- config/signpost/cheatsheet.luau and json.luau, and sets the vars with omniwmctl.
local settings = require("./settings")
local cheatsheet = require("./cheatsheet")

-- Apple's own apps, so every Mac has their icons.
settings.workspaces = {
    { name = "1", displayName = "Web" },
    { name = "2", displayName = "Mail" },
    { name = "3", displayName = "Chat" },
    { name = "4", displayName = "Music" },
}
settings.appRules = {
    { bundleId = "com.apple.Safari", assignToWorkspace = "1" },
    { bundleId = "com.apple.Notes", assignToWorkspace = "1" },
    { bundleId = "com.apple.mail", assignToWorkspace = "2" },
    { bundleId = "com.apple.iCal", assignToWorkspace = "2" },
    { bundleId = "com.apple.MobileSMS", assignToWorkspace = "3" },
    { bundleId = "com.apple.FaceTime", assignToWorkspace = "3" },
    { bundleId = "com.apple.Music", assignToWorkspace = "4" },
    { bundleId = "com.apple.podcasts", assignToWorkspace = "4" },
    { bundleId = "com.apple.calculator", layout = "float" },
    { bundleId = "com.apple.systempreferences", layout = "float" },
    { bundleId = "com.apple.PhotoBooth", layout = "float" },
}

-- Signpost's own keys, as setup() lists them.
local hyper = cheatsheet.settingsHyper(settings)
local listed, sheetHotkey = {}, nil
for _, k in cheatsheet.signpostKeys(nil) do
    local shown = cheatsheet.shownBinding(k.binding, hyper, hyper)
    if k.id == "signpost.cheatSheet" then
        sheetHotkey = shown
    else
        table.insert(listed, { id = k.id, binding = shown })
    end
end

local payload = cheatsheet.payload(settings, { hotkeys = listed, sheetHotkey = sheetHotkey, prefs = {} })
local chunks = cheatsheet.chunks(payload, 4000)
for i, chunk in chunks do
    print("signpost.sheet." .. i .. "\t" .. chunk)
end
print("signpost.sheet.count\t" .. #chunks)
print("signpost.sheet.version\t" .. cheatsheet.version(payload))
