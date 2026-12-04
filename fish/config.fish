fish_add_path --path "$HOME/.local/bin"

if status is-interactive
    command -sq starship; and starship init fish | source
    command -sq atuin; and atuin init fish --disable-up-arrow | source

    ## Delay shell integrations until the first fish_prompt
    function __lazy_init --on-event fish_prompt
        functions -e __lazy_init

        command -sq zoxide; and zoxide init fish | source
        command -sq fzf; and fzf --fish | FZF_CTRL_R_COMMAND= source
    end
end

set -gx LESS -R

# ----- local functions -----

for file in "$__fish_config_dir"/functions/local/*.fish
    test -f "$file"; and source "$file"
end

# bun
set --export BUN_INSTALL "$HOME/.bun"
fish_add_path --path "$BUN_INSTALL/bin"
