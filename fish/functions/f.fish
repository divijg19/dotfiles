function f
    set -l target (fd $argv | fzf --query="$argv")

    test -z "$target"; and return

    if test -d "$target"
        cd "$target"
    else
        command nvim -- "$target"; or command vim -- "$target"; or command vi -- "$target"
    end
end
