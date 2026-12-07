-- apps.lua
-- Programs launched from keybinds and autostart.

return {
    terminal = "foot",
    fileManager = "dolphin",
    menu = "wofi --show drun",
    browser = "brave-browser --new-window https://www.google.com/",
    chat = "brave-browser --new-window https://chatgpt.com/",
    editor = "fish -c v",
}
