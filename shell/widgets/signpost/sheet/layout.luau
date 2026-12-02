--!strict
-- Which column each card goes in. Tallest cards are placed first, each into the shortest
-- column, so one long group can't push a column past the panel. Columns are then numbered by
-- their first card, so the sheet still reads in group order from left to right.

local layout = {}

-- `sizes[i]` is card i's height in rows; returns its column, 1..n.
function layout.columns(sizes: { number }, n: number): { number }
    local order = table.create(#sizes, 0)
    for i = 1, #sizes do
        order[i] = i
    end
    table.sort(order, function(a, b)
        if sizes[a] ~= sizes[b] then return sizes[a] > sizes[b] end
        return a < b
    end)

    local heights = table.create(n, 0)
    local raw = table.create(#sizes, 0)
    for _, i in order do
        local best = 1
        for c = 2, n do
            if heights[c] < heights[best] then best = c end
        end
        raw[i] = best
        heights[best] += sizes[i]
    end

    -- Renumber: the column holding the earliest card becomes 1, and so on.
    local rename: { [number]: number } = {}
    local next = 0
    local out = table.create(#sizes, 0)
    for i, c in raw do
        if not rename[c] then
            next += 1
            rename[c] = next
        end
        out[i] = rename[c]
    end
    return out
end

return layout
