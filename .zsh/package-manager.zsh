#!/bin/bash
# Package Manager Unification
# ---
# Shared commands to detect and use the correct package manager according to the distribution
# This provides unified commands that work across different Linux distributions and macOS

# Function to detect the package manager
detect_package_manager() {
    # Check for various package managers in order of preference
    if command -v xbps-install >/dev/null 2>&1; then
        echo "xbps"
    elif command -v pacman >/dev/null 2>&1; then
        echo "pacman"
    elif command -v apt >/dev/null 2>&1; then
        echo "apt"
    elif command -v dnf >/dev/null 2>&1; then
        echo "dnf"
    elif command -v yum >/dev/null 2>&1; then
        echo "yum"
    elif command -v zypper >/dev/null 2>&1; then
        echo "zypper"
    elif command -v brew >/dev/null 2>&1; then
        echo "brew"
    elif command -v port >/dev/null 2>&1; then
        echo "port"
    elif command -v flatpak >/dev/null 2>&1; then
        echo "flatpak"
    else
        echo "unknown"
    fi
}

# Function to run/launch applications
pkg_run_app() {
    if [[ $# -eq 0 || -z "$1" ]]; then
        printf 'Usage: pkg-run <application-name> [arguments...]\n' >&2
        return 2
    fi
    local app_name="$1" app_id app_ids dir
    shift

    # Match exact application IDs, not display names or partial matches.
    if command -v flatpak >/dev/null 2>&1; then
        if app_ids=$(flatpak list --app --columns=application 2>/dev/null); then
            while IFS= read -r app_id; do
                if [[ "$app_id" == "$app_name" ]]; then
                    flatpak run "$app_name" "$@"
                    return $?
                fi
            done <<< "$app_ids"
        fi
    fi

    if command -v "$app_name" >/dev/null 2>&1; then
        "$app_name" "$@"
        return $?
    fi

    # Known fallback locations; avoid a quoted, non-expanding wildcard.
    for dir in /usr/bin /usr/local/bin /opt/homebrew/bin /opt/local/bin "$HOME/.local/bin"; do
        if [[ -f "$dir/$app_name" && -x "$dir/$app_name" ]]; then
            "$dir/$app_name" "$@"
            return $?
        fi
    done

    printf "Application '%s' not found. Use its exact Flatpak ID or a command in PATH.\n" "$app_name" >&2
    return 127
}

# Function to execute package manager commands
pkg_exec() {
    if [[ $# -eq 0 ]]; then
        printf 'Usage: pkg_exec <install|update|search|remove|list|info|run> [arguments...]\n' >&2
        return 2
    fi
    local action="$1"
    shift

    case "$action" in
        run) pkg_run_app "$@"; return $? ;;
        install|search|remove|info)
            if [[ $# -eq 0 ]]; then
                printf '%s requires at least one argument.\n' "$action" >&2
                return 2
            fi
            ;;
        update|list)
            if [[ $# -ne 0 ]]; then
                printf '%s does not accept arguments.\n' "$action" >&2
                return 2
            fi
            ;;
        *)
            printf 'Unknown action: %s\n' "$action" >&2
            return 2
            ;;
    esac

    local pkg_manager
    pkg_manager=$(detect_package_manager)
    
    case $pkg_manager in
        "xbps")
            case $action in
                "install") sudo xbps-install "$@" ;;
                "update") sudo xbps-install -Su ;;
                "search") xbps-query -Rs "$@" ;;
                "remove") sudo xbps-remove "$@" ;;
                "list") xbps-query -l ;;
                "info") xbps-query -R "$@" ;;
                *) echo "Unknown action: $action" ;;
            esac
            ;;
        "pacman")
            case $action in
                "install") sudo pacman -S "$@" ;;
                "update") sudo pacman -Syu ;;
                "search") pacman -Ss "$@" ;;
                "remove") sudo pacman -R "$@" ;;
                "list") pacman -Q ;;
                "info") pacman -Si "$@" ;;
                *) echo "Unknown action: $action" ;;
            esac
            ;;
        "apt")
            case $action in
                "install") sudo apt install "$@" ;;
                "update") sudo apt update && sudo apt upgrade ;;
                "search") apt search "$@" ;;
                "remove") sudo apt remove "$@" ;;
                "list") apt list --installed ;;
                "info") apt show "$@" ;;
                *) echo "Unknown action: $action" ;;
            esac
            ;;
        "dnf")
            case $action in
                "install") sudo dnf install "$@" ;;
                "update") sudo dnf update ;;
                "search") dnf search "$@" ;;
                "remove") sudo dnf remove "$@" ;;
                "list") dnf list installed ;;
                "info") dnf info "$@" ;;
                *) echo "Unknown action: $action" ;;
            esac
            ;;
        "yum")
            case $action in
                "install") sudo yum install "$@" ;;
                "update") sudo yum update ;;
                "search") yum search "$@" ;;
                "remove") sudo yum remove "$@" ;;
                "list") yum list installed ;;
                "info") yum info "$@" ;;
                *) echo "Unknown action: $action" ;;
            esac
            ;;
        "zypper")
            case $action in
                "install") sudo zypper install "$@" ;;
                "update") sudo zypper update ;;
                "search") zypper search "$@" ;;
                "remove") sudo zypper remove "$@" ;;
                "list") zypper search --installed-only ;;
                "info") zypper info "$@" ;;
                *) echo "Unknown action: $action" ;;
            esac
            ;;
        "brew")
            case $action in
                "install") brew install "$@" ;;
                "update") brew update && brew upgrade ;;
                "search") brew search "$@" ;;
                "remove") brew uninstall "$@" ;;
                "list") brew list ;;
                "info") brew info "$@" ;;
                *) echo "Unknown action: $action" ;;
            esac
            ;;
        "port")
            case $action in
                "install") sudo port install "$@" ;;
                "update") sudo port selfupdate && sudo port upgrade outdated ;;
                "search") port search "$@" ;;
                "remove") sudo port uninstall "$@" ;;
                "list") port installed ;;
                "info") port info "$@" ;;
                *) echo "Unknown action: $action" ;;
            esac
            ;;
        "flatpak")
            case $action in
                "install") flatpak install "$@" ;;
                "update") flatpak update ;;
                "search") flatpak search "$@" ;;
                "remove") flatpak uninstall "$@" ;;
                "list") flatpak list ;;
                "info") flatpak info "$@" ;;
                *) echo "Unknown action: $action" ;;
            esac
            ;;
        *)
            printf 'No supported package manager found. Please install packages manually.\n' >&2
            return 1
            ;;
    esac
}

# Share one dispatcher between interactive aliases and direct script calls.
PKG_MANAGER=$(detect_package_manager)
export PKG_MANAGER
alias pkg-install='pkg_exec install'
alias pkg-update='pkg_exec update'
alias pkg-search='pkg_exec search'
alias pkg-remove='pkg_exec remove'
alias pkg-list='pkg_exec list'
alias pkg-info='pkg_exec info'
alias pkg-run='pkg_run_app'

# Support both Bash script execution and sourcing from Zsh.
if [ -n "${ZSH_VERSION:-}" ]; then
    if [[ "$ZSH_EVAL_CONTEXT" == toplevel ]]; then
        pkg_exec "$@"
    fi
elif [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    pkg_exec "$@"
fi
