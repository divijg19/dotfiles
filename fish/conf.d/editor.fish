if set -l editor (__dotfiles_editor)
    abbr -a v $editor
    if not set -q EDITOR; and not set -q VISUAL
        set -gx EDITOR $editor
        set -gx VISUAL $editor
    end
end
