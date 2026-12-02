--!strict
-- Reads the cheat-sheet payload that config/signpost/cheatsheet.luau publishes as shell vars
-- signpost.sheet.<n>, .count and .version. Returns it only when the chunks form the set the
-- version stamp names, so a set caught mid-publish (new chunk 1, old chunk 2) is never read.

local data = {}

-- Same stamp as cheatsheet.version (tests/sheet-data.test.luau checks they agree).
function data.version(text: string): string
    local h = 0
    for i = 1, #text do
        h = (h * 31 + string.byte(text, i)) % 2147483647
    end
    return string.format("%d-%x", #text, h)
end

function data.assemble(vars: { [string]: string }): string?
    local count = tonumber(vars["signpost.sheet.count"] or "")
    local version = vars["signpost.sheet.version"]
    if not count or not version then return nil end
    local parts: { string } = {}
    for i = 1, count do
        local part = vars["signpost.sheet." .. i]
        if not part then return nil end
        parts[i] = part
    end
    local text = table.concat(parts)
    return if data.version(text) == version then text else nil
end

-- A cheap identity for the published set (stamp, count and chunk sizes), without joining or
-- hashing it: the widget remembers a set that failed to assemble and skips it until it changes.
function data.key(vars: { [string]: string }): string
    local count = tonumber(vars["signpost.sheet.count"] or "") or 0
    local parts = { vars["signpost.sheet.version"] or "", tostring(count) }
    for i = 1, count do
        local part = vars["signpost.sheet." .. i]
        table.insert(parts, if part then tostring(#part) else "-")
    end
    return table.concat(parts, "|")
end

return data
