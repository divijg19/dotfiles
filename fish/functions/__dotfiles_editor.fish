function __dotfiles_editor
    for editor in nvim vim vi
        if command -q $editor
            printf '%s\n' "$editor"
            return 0
        end
    end
    return 127
end
