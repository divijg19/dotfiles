function f
    set -l target (__dotfiles_pick_path f $argv)
    or return $status

    test -z "$target"; and return 0

    if test -d "$target"
        cd -- "$target"
    else
        v -- "$target"
    end
end
