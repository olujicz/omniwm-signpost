-- Pomodoro for Signpost's island: focus and break sessions, timed in the island. With
-- setup{ componentsOnHover = true } it stays hidden until the pointer is on the notch.
-- Add it under island.components in shell/shell.luau: { id = "pomodoro", widget = "signpost-pomodoro" }
return {
    title = "Pomodoro",
    icon = "timer",
    views = { "compact", "expanded", "overlay" },
    options = {
        focus = {
            type = "number",
            title = "Focus (minutes)",
            default = 25,
            min = 1,
            max = 180,
            step = 1,
        },
        shortBreak = {
            type = "number",
            title = "Short break (minutes)",
            default = 5,
            min = 1,
            max = 60,
            step = 1,
        },
        longBreak = {
            type = "number",
            title = "Long break (minutes)",
            default = 15,
            min = 1,
            max = 120,
            step = 1,
        },
        rounds = {
            type = "number",
            title = "Focus sessions before a long break",
            default = 4,
            min = 1,
            max = 12,
            step = 1,
        },
        breakTone = {
            type = "choice",
            title = "Break messages",
            default = "gentle",
            choices = { "gentle", "firm" },
        },
        discipline = {
            type = "choice",
            title = "Skipped breaks",
            default = "escalating",
            choices = { "escalating", "strict", "off" },
        },
    },
}
