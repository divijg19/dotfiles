function fe
    set -l file (__dotfiles_pick_path fe)
    or return $status

    if test -n "$file"
        v -- "$file"
    end
end
