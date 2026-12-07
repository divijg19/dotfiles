-- theme.lua
-- Shared visual values so options, binds and rules stay in sync.

return {
    gaps = {
        inner = 3,
        outer = 8,
    },
    border = {
        size = 2,
        active = { "rgba(b8e6ffff)", "rgba(1e3a5fff)" },
        angle = 45,
        inactive = "rgba(595959aa)",
    },
    rounding = 10,
    opacity = {
        terminal = "0.9 0.8",
        fileManager = "0.95 0.9",
        spotify = "0.95 0.9",
        brave = "0.95 0.9",
    },
}
