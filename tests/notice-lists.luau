-- Prints the notice looks, then the accent names, one line each, sorted: tests/notice-cli.test.sh
-- checks bin/signpost-notice accepts the same ones as the widget.
local message = require("../shell/widgets/signpost/message")

local looks = table.clone(message.LOOKS)
table.sort(looks)
local accents = {}
for name in message.ACCENTS do
    table.insert(accents, name)
end
table.sort(accents)
print(table.concat(looks, " "))
print(table.concat(accents, " "))
