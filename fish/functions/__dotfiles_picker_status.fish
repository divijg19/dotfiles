function __dotfiles_picker_status --argument-names caller picker_status producer producer_status
    switch $picker_status
        case 0 1 130
            # The picker may close its input before the producer finishes.
            if not contains -- "$producer_status" 0 141
                printf '%s: %s failed (exit %s).\n' "$caller" "$producer" "$producer_status" >&2
                return $producer_status
            end
            return 0
        case '*'
            return $picker_status
    end
end
