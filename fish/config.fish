if status is-interactive
    command -sq starship; and starship init fish | source

    ## Delay shell integrations until the first fish_prompt
    function __lazy_init --on-event fish_prompt
        functions -e __lazy_init

        command -sq atuin; and atuin init fish --disable-up-arrow | source
        command -sq zoxide; and zoxide init fish | source
        if command -q fzf
            if set -l integration "$(command fzf --fish 2>/dev/null)"
                printf '%s\n' "$integration" | FZF_CTRL_R_COMMAND= source
            end
        end
    end
end

set -q LESS; or set -gx LESS -R

# ----- local functions -----

for file in "$__fish_config_dir"/functions/local/*.fish
    test -f "$file"; and source "$file"
end
