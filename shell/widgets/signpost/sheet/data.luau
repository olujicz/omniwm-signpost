--!strict
-- Reads the cheat-sheet payload that config/signpost/cheatsheet.luau publishes as shell vars
-- signpost.sheet.<n>, .count and .version. Returns it only when the chunks form the set the
-- version stamp names, so a set caught mid-publish (new chunk 1, old chunk 2) is never read.

local data = {}

-- The most chunks read: the config half sends 4000-byte chunks of a payload of some 7 KB, so this
-- (about 1 MB) is far past any real sheet. A larger count is not a set the widget reads.
data.MAX_CHUNKS = 256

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
    if not count or not version or count > data.MAX_CHUNKS then return nil end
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
    for i = 1, math.min(count, data.MAX_CHUNKS) do
        local part = vars["signpost.sheet." .. i]
        if not part then
            -- The set can't assemble past a missing chunk: the rest doesn't change that.
            table.insert(parts, "-")
            break
        end
        table.insert(parts, tostring(#part))
    end
    return table.concat(parts, "|")
end

return data
