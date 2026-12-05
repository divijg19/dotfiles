function __gid_color
    if isatty stdout; and not set -q NO_COLOR
        set_color $argv
    end
end

function __gid_heading
    printf '  '
    __gid_color --bold cyan
    printf '%s' "$argv[1]"
    __gid_color normal
    printf '\n'
end

function __gid_section
    printf '\n'
    __gid_heading "$argv[1]"
end

# The first line follows a label; explicit continuation lines use its value column.
function __gid_value --argument-names column value
    set -l lines (string split \n -- "$value")
    printf '%s\n' "$lines[1]"
    for line in $lines[2..-1]
        if test -n "$line"
            printf '%*s%s\n' $column '' "$line"
        else
            printf '\n'
        end
    end
end

function __gid_fields
    set -l gutter $argv[1]
    set -l width $argv[2]
    set -e argv[1..2]
    set -l column (math "$gutter + $width + 2")
    while set -q argv[2]
        set -l value "$argv[2]"
        test -n "$value"; or set value "Not set"
        printf '%*s' $gutter ''
        __gid_color --dim
        printf '%-*s' $width "$argv[1]"
        __gid_color normal
        printf '  '
        __gid_value $column "$value"
        set -e argv[1..2]
    end
end

function __gid_result --argument-names kind label message
    set -l code 0
    printf '  '
    switch "$kind"
        case PASS
            __gid_color --bold green
        case WARN
            __gid_color --bold yellow
            set code 3
        case FAIL
            __gid_color --bold red
            set code 1
    end
    printf '%s' "$kind"
    __gid_color normal
    printf '  %-10s  ' "$label"
    __gid_value 20 "$message"
    for detail in $argv[4..-1]
        printf '%20s' ''
        __gid_value 20 "$detail"
    end
    return $code
end

function __gid_short_path --argument-names path
    if test "$path" = "$HOME"
        echo '~'
    else if test -n "$HOME"
        string replace -r -- '^'(string escape --style=regex -- "$HOME/") '~/' "$path"
    else
        printf '%s\n' "$path"
    end
end

function __gid_ident --argument-names role
    set -l options
    if test "$argv[2]" = configured
        # Ask Git for the configured identity without environment or machine defaults.
        set -fu GIT_"$role"_NAME
        set -fu GIT_"$role"_EMAIL
        set -fu GIT_"$role"_DATE
        set -fu EMAIL
        set options -c user.useConfigOnly=true
    end
    # The date can differ across calls (or be overridden); compare only the identity.
    git $options var GIT_"$role"_IDENT 2>/dev/null |
        string match -rg '^(.+ <[^<>]+>) -?[0-9]+ [+-][0-9]{4}$'
end

function __gid_identity
    __gid_section Identity
    set -l author (__gid_ident AUTHOR)
    set -l committer (__gid_ident COMMITTER)
    set -l fields
    set -l shared 0
    if test -n "$author"; and test "$author" = "$committer"
        set -l parts (string match -rg '^(.+) <([^<>]+)>$' -- "$author")
        set -a fields Name "$parts[1]" Email "$parts[2]"
        set shared 1
    end
    for label in Author Committer
        set -l role (string upper -- "$label")
        set -l actual "$author"
        test "$label" = Committer; and set actual "$committer"
        set -l expected (__gid_ident "$role" configured)
        set -l description "Matches configuration"
        if test -z "$actual"
            set description "Could not resolve a complete identity"
        else if test -z "$expected"
            set description "No complete configured identity"
        else if test "$expected" != "$actual"
            set description "Differs from configuration; configured: $expected"
        end
        if test $shared -eq 0; and test -n "$actual"
            set description "$actual ($description)"
        end
        set -a fields "$label" "$description"
    end
    __gid_fields 2 12 $fields
end

function __gid_check_identity --argument-names label
    set -l role (string upper -- "$label")
    set -l expected (__gid_ident "$role" configured)
    set -l actual (__gid_ident "$role")
    if test -n "$actual"; and test "$actual" = "$expected"
        __gid_result PASS "$label" "Matches configured identity"
        return 0
    end

    set -l reason "Resolved identity differs from configuration"
    if test -z "$expected"
        set reason "No complete configured identity"
    else if test -z "$actual"
        set reason "Git could not resolve a complete identity"
    end
    __gid_result FAIL "$label" "$reason"
    __gid_fields 20 8 Expected "$expected" Actual "$actual"
    return 1
end

function __gid_signing --argument-names mode root
    set -l format (git config --default openpgp --get gpg.format | string collect)
    set -l auto (git config --bool --default false --get commit.gpgsign 2>/dev/null; or echo invalid)
    set -l key (git config --path --get user.signingKey 2>/dev/null | string collect)
    set -l default_key (git config --get gpg.ssh.defaultKeyCommand | string collect)
    if test "$mode" = info
        __gid_section Signing
        set -l commits Disabled
        test "$auto" = true; and set commits Enabled
        test "$auto" = invalid; and set commits Invalid
        set -l display_format "$format"
        test "$format" = ssh; and set display_format SSH
        set -l key_field Key (__gid_short_path "$key" | string collect -a)
        if test -z "$key"; and test -n "$default_key"
            set key_field "Key command" "$default_key"
        end
        __gid_fields 2 12 Format "$display_format" $key_field Commits "$commits"
        return 0
    end

    set -l issues
    if test "$format" != ssh
        set -a issues "Expected gpg.format=ssh; actual: $format."
    end
    if test "$auto" != true
        set -a issues "Expected commit.gpgSign=true; actual: $auto."
    end
    if test "$format" = ssh
        if test -z "$key"
            test -n "$default_key"; or set -a issues "No SSH signing key is configured."
        else if not string match -rq '^(key::|ssh-)' -- "$key"
            set -l path "$key"
            string match -q '/*' -- "$path"; or set path "$root/$path"
            if not test -f "$path"; or not test -r "$path"
                set -a issues "Signing key file is missing or unreadable: "(__gid_short_path "$key")
            end
        end
    end
    if set -q issues[1]
        __gid_result FAIL Signing "SSH commit signing is misconfigured" $issues
    else if test -z "$key"
        __gid_result WARN Signing "Signing key is selected by command; key availability was not checked"
    else
        __gid_result PASS Signing "SSH signing configured"
    end
end

function __gid_host_valid --argument-names host
    string match -rq '^[a-zA-Z0-9][a-zA-Z0-9_.-]*\z' -- "$host"
end

function __gid_remote_transport --argument-names url expected_host
    # Status 4 denotes a URL outside the GitHub transport policy.
    string match -iq 'file://*' -- "$url"; and return 4
    # Parse the authority only; owner and repository names say nothing about authentication.
    string match -rq '^(?<transport>[^:/]+)://(?:(?<user>[^/@]*)@)?(?<host>[^/:?#]+)(?::(?<port>[^/?#]*))?(?:[/?#]|\z)' -- "$url"
    or string match -rq '^(?:(?<user>[^@/:]+)@)?(?<host>[^/:]+):[^:]' -- "$url"
    __gid_host_valid "$host"; or return 4
    set host (string lower -- (string trim -r -c . -- "$host"))
    set -l ssh_transport 1
    if not contains -- "$transport" '' ssh git+ssh ssh+git
        set ssh_transport 0
    end

    if not contains -- "$host" "$expected_host" github.com ssh.github.com; and not string match -q 'github-*' -- "$host"
        if test $ssh_transport -eq 0
            return 4
        end
        set -l options
        test -n "$user"; and set -a options -l "$user"
        test -n "$port"; and set -a options -p "$port"
        set -l config (command ssh -G -o CanonicalizeHostname=no $options -- "$host" 2>/dev/null)
        or begin
            printf "Could not determine whether '%s' is a GitHub SSH alias.\n" "$host"
            return 3
        end
        if not string match -irq '^hostname (github\.com|ssh\.github\.com)\.?\z' -- $config
            return 4
        end
    end

    if test -z "$expected_host"
        echo "Cannot validate GitHub transport; gid.sshHost is unset."
        return 3
    else if test $ssh_transport -eq 1; and test "$host" = "$expected_host"; and test "$user" = git
        if test -n "$port"; and not string match -rq '^[0-9]+\z' -- "$port"
            echo "Invalid SSH port: $port"
            return 1
        end
        return 0
    else
        echo "GitHub remote must use SSH as git@$expected_host."
        return 1
    end
end

function __gid_remotes --argument-names mode host
    if test "$mode" = info
        __gid_section Remotes
    else if test "$mode" = remotes
        printf '\n'
    end
    set -l remotes (git remote 2>/dev/null)
    or begin
        __gid_result FAIL Remotes "Could not list Git remotes"
        return 1
    end
    if not set -q remotes[1]
        __gid_result WARN Remotes "No remotes configured"
        return $status
    end

    set -l errors
    set -l warnings
    set -l matched 0
    if test "$mode" != info; and test -n "$host"; and not __gid_host_valid "$host"
        set -a errors "Invalid gid.sshHost: $host"
    end
    set -l expected_host (string lower -- (string trim -r -c . -- "$host"))
    for remote in $remotes
        set -l fetch (git remote get-url --all -- "$remote" 2>/dev/null)
        or set -a errors "$remote: Could not resolve fetch URLs."
        set -l push (git remote get-url --all --push -- "$remote" 2>/dev/null)
        or set -a errors "$remote: Could not resolve push URLs."

        set -l directions "Fetch & push"
        if test "$(string join \n -- $fetch)" != "$(string join \n -- $push)"
            set directions Fetch Push
        end
        set -l fields
        for direction in $directions
            set -l urls $fetch
            test "$direction" = Push; and set urls $push
            for url in $urls
                # Keep embedded URL passwords/tokens out of diagnostics.
                set -l display (string replace -ri '^((?:https?|ftp)://)[^/@]+@|^([^:/]+://)[^/@]*:[^/@]*@' '$1$2[redacted]@' -- "$url")
                set -a fields "$direction" "$display"
                if test "$mode" != info
                    set -l issue (__gid_remote_transport "$url" "$expected_host")
                    switch $status
                        case 0
                            set matched 1
                        case 1
                            set -a errors "$remote ($direction): $issue Actual: $display"
                        case 3
                            set -a warnings "$remote ($direction): $issue"
                    end
                end
            end
        end
        if test "$mode" != check
            printf '    %s\n' "$remote"
            __gid_fields 6 12 $fields
        end
    end
    if test "$mode" = remotes; or begin
            test "$mode" = info; and set -q errors[1]
        end
        printf '\n'
    end
    if set -q errors[1]
        __gid_result FAIL Remotes "Remote transport problems found" $errors $warnings
    else if set -q warnings[1]
        __gid_result WARN Remotes "Could not validate every remote" $warnings
    else if test "$mode" != info
        if test $matched -eq 1
            __gid_result PASS Remotes "All GitHub transport aliases match"
        else
            __gid_result PASS Remotes "No GitHub remotes to validate"
        end
    else
        return 0
    end
end

function __gid_account_result --argument-names service expected actual
    if test -z "$actual"
        __gid_result FAIL "$service" "Authentication could not be confirmed" $argv[4..-1]
    else if test (string lower -- "$actual") != (string lower -- "$expected")
        __gid_result FAIL "$service" "Authentication does not match repository identity"
        __gid_fields 20 8 Expected "$expected" Actual "$actual"
        return 1
    else
        __gid_result PASS "$service" "Authenticated as $actual"
    end
end

function __gid_ssh --argument-names account host
    if test -z "$account"; or not __gid_host_valid "$host"
        __gid_result FAIL SSH "Verification requires gid.account and a valid gid.sshHost"
        return 1
    end
    if not command -sq ssh
        __gid_result FAIL SSH "ssh is unavailable"
        return 1
    end
    set -l output (command ssh -nT -o BatchMode=yes -o ConnectTimeout=8 \
        -o StrictHostKeyChecking=yes -o CheckHostIP=no -o UpdateHostKeys=no \
        -o AddKeysToAgent=no -o ControlPath=none \
        -o PermitLocalCommand=no -o ClearAllForwardings=yes -o ForwardAgent=no -o RemoteCommand=none \
        -- "git@$host" 2>&1)
    set -l ssh_status $status
    # GitHub denies shell access with exit 1 even after successful authentication.
    set -l login
    if contains -- $ssh_status 0 1
        set login (string match -rg "^Hi ([a-zA-Z0-9/-]+)! You've successfully authenticated, but GitHub does not provide shell access\.\$" -- $output)
    end
    __gid_account_result SSH "$account" "$login" "SSH exit status: $ssh_status"
end

function __gid_gh --argument-names account
    if not command -sq gh
        __gid_result FAIL "GitHub CLI" "gh is unavailable"
        return 1
    end
    if test -z "$account"
        __gid_result FAIL "GitHub CLI" "Verification requires gid.account"
        return 1
    end
    # /user reports the token actually in use, including environment overrides.
    set -lx GH_PROMPT_DISABLED 1
    set -lx GH_NO_UPDATE_NOTIFIER 1
    set -lx GH_NO_EXTENSION_UPDATE_NOTIFIER 1
    set -l login (command gh api --hostname github.com --method GET user --jq .login 2>/dev/null)
    or set login
    __gid_account_result "GitHub CLI" "$account" "$login"
end

function __gid_origins
    __gid_section "Configuration origins"
    set -l sources
    set -l groups
    set -l overrides author.name author.email committer.name committer.email core.sshCommand ssh.variant
    set -l has_overrides 0
    for key in gid.account gid.sshHost user.name user.email user.useConfigOnly user.signingKey \
        commit.gpgSign gpg.format gpg.ssh.program gpg.ssh.defaultKeyCommand \
        gpg.ssh.allowedSignersFile $overrides
        set -l entry (git config --null --show-scope --show-origin --get "$key" | string split0)
        set -q entry[2]; or continue
        contains -- "$key" $overrides; and set has_overrides 1
        set -l origin "$entry[2]"
        if string match -q 'file:*' -- "$origin"
            set origin (__gid_short_path (string sub -s 6 -- "$origin"))
        end
        set -l source "$entry[1] · $origin"
        set -l index (contains -i -- "$source" $sources)
        if test -n "$index"
            set groups[$index] "$groups[$index] $key"
        else
            set -a sources "$source"
            set -a groups "$key"
        end
    end
    set -l index 0
    for source in $sources
        set index (math $index + 1)
        printf '    '
        __gid_value 4 "$source"
        printf '      %s\n' (string split ' ' -- "$groups[$index]")
    end
    if not set -q sources[1]
        echo "  No identity settings configured."
    end
    set -l environment
    for key in GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL \
        EMAIL GIT_SSH_COMMAND GIT_SSH GIT_SSH_VARIANT
        set -qx "$key"; and set -a environment "$key"
    end
    if set -q environment[1]
        printf '\n  Environment overrides: %s\n' (string join ', ' -- $environment)
    else if test $has_overrides -eq 0
        echo
        echo "  No author, committer or transport overrides configured."
    end
end

function __gid_check --argument-names root account host
    set -l passed 0
    set -l warnings 0
    set -l failed 0
    echo
    for check in Author Committer Signing Remotes SSH "GitHub CLI"
        switch "$check"
            case Author Committer
                __gid_check_identity "$check"
            case Signing
                __gid_signing check "$root"
            case Remotes
                __gid_remotes check "$host"
            case SSH
                __gid_ssh "$account" "$host"
            case "GitHub CLI"
                __gid_gh "$account"
        end
        switch $status
            case 0
                set passed (math $passed + 1)
            case 3
                set warnings (math $warnings + 1)
            case '*'
                set failed (math $failed + 1)
        end
    end
    set -l warning_label warnings
    test $warnings -eq 1; and set warning_label warning
    printf '\n  %d passed · %d %s · %d failed\n' $passed $warnings "$warning_label" $failed
    echo "  Operational signing not tested."
    test $failed -eq 0
end

function gid --description "Inspect Git identity, signing, and authentication"
    set -l mode "$argv[1]"
    if set -q argv[2]; or begin
            set -q argv[1]; and not contains -- "$mode" check ssh remotes help -h --help
        end
        echo "  Usage: gid [check|ssh|remotes|help|-h|--help]"
        return 2
    end
    if contains -- "$mode" help -h --help
        set -l help_command 'gid help, -h, --help'
        __gid_heading GID
        echo "  Git and GitHub identity diagnostics."
        echo
        __gid_fields 2 (string length -- "$help_command") \
            gid "Inspect identity and configuration" \
            "gid check" "Validate identity and authentication" \
            "gid ssh" "Verify SSH authentication" \
            "gid remotes" "Inspect remote configuration" \
            "$help_command" "Show help"
        return 0
    end
    if not command -sq git
        __gid_result FAIL Git "git is unavailable"
        return 1
    end
    set -l inside (git rev-parse --is-inside-work-tree 2>/dev/null)
    if test "$inside" != true
        __gid_result FAIL Git "Not inside a Git working tree"
        return 1
    end

    set -l root (git rev-parse --show-toplevel)
    set -l account (git config --get gid.account | string collect)
    set -l host (git config --get gid.sshHost | string collect)
    switch "$mode"
        case ssh
            __gid_heading "GID · SSH"
            __gid_fields 2 12 "SSH host" "$host" Expected "$account"
            echo
            __gid_ssh "$account" "$host"
        case remotes
            __gid_heading "GID · Remotes"
            __gid_remotes "$mode" "$host"
            test $status -ne 1
        case check
            __gid_heading "GID · Check"
            __gid_fields 2 12 Repository (path basename -- "$root") Account "$account"
            __gid_check "$root" "$account" "$host"
        case ''
            __gid_heading GID
            __gid_fields 2 12 Root (__gid_short_path "$root") \
                Branch (git symbolic-ref --quiet --short HEAD; or echo detached) Account "$account"
            __gid_identity
            __gid_signing info "$root"
            __gid_section Authentication
            __gid_fields 2 12 "SSH host" "$host"
            __gid_remotes info "$host"
            set -l remote_status $status
            __gid_origins
            printf '\n  Configuration only. Run `gid check` for diagnostics.\n'
            test $remote_status -ne 1
    end
end
