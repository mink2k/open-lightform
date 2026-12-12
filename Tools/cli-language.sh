# Shared language selection for the user-facing launchers. Source from the repo root.
ol_cli_language() {
    local preference="${OPEN_LIGHTFORM_LANGUAGE:-}"
    if [[ -z "$preference" ]]; then
        preference="${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}"
        case "$preference" in
            de*|en*) ;;
            *) preference=$(defaults read -g AppleLanguages 2>/dev/null | sed -nE 's/^[[:space:]]*"(de|en)[^"]*".*/\1/p' | head -n 1 || true) ;;
        esac
    fi
    case "$preference" in
        en*) printf '%s\n' en ;;
        *) printf '%s\n' de ;;
    esac
}
