if set -l editor (__dotfiles_editor)
    if not set -q EDITOR; and not set -q VISUAL
        set -gx EDITOR $editor
        set -gx VISUAL $editor
    end
end
