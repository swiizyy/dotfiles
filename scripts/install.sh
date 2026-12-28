#!/usr/bin/env bash
# Link individual files without overwriting existing configuration.
set -eu

repo_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
target_home="${HOME:?HOME must be set}"
dry_run=false
files=()

usage() {
    printf 'Usage: bash scripts/install.sh [--dry-run|--backup|--doctor|--uninstall] [all|zsh|starship|ssh|warp|git|hushlogin ...]\n'
}

mode=install
case "${1:-}" in
    --backup|--doctor|--uninstall) mode=${1#--}; shift ;;
esac
if [[ "$mode" != install && $# -gt 0 ]]; then
    usage >&2
    exit 2
fi
if [[ "${1:-}" == "--dry-run" ]]; then
    dry_run=true
    shift
fi
if [[ "${1:-}" == "--help" ]]; then
    usage
    exit 0
fi
if [[ $# -eq 0 ]]; then
    set -- all
fi

add_component() {
    local component="$1" source
    case "$component" in
        all)
            for component in zsh starship ssh warp git hushlogin; do
                add_component "$component"
            done
            ;;
        zsh)
            files+=(".zshrc" ".zshenv")
            for source in "$repo_dir"/.zsh/*.zsh; do
                files+=("${source#"$repo_dir"/}")
            done
            ;;
        starship) files+=(".config/starship.toml") ;;
        ssh) files+=(".ssh/config") ;;
        warp)
            for source in "$repo_dir"/.warp/themes/*.yml "$repo_dir"/.warp/workflows/*.yml; do
                files+=("${source#"$repo_dir"/}")
            done
            ;;
        git) files+=(".gitconfig" ".gitignore_global" ".stCommitMsg") ;;
        hushlogin) files+=(".hushlogin") ;;
        *)
            printf 'Unknown component: %s\n' "$component" >&2
            usage >&2
            exit 2
            ;;
    esac
}

for component in "$@"; do
    add_component "$component"
done

case "$mode" in
    backup)
        umask 077
        backup=$(mktemp -d "$target_home/dotfiles-backup.XXXXXXXX")
        echo "Backup: $backup"
        for fragment in "$target_home"/.ssh/config.d/*.conf; do
            if [[ -f "$fragment" && ! -L "$fragment" ]]; then
                files+=("${fragment#"$target_home"/}")
            fi
        done
        for file in "${files[@]}" .gitconfig.local .ssh/config.local .zshrc.local; do
            destination="$target_home/$file"
            if [[ -f "$destination" ]]; then
                mkdir -p "$(dirname "$backup/$file")"
                cp -L "$destination" "$backup/$file"
            elif [[ -e "$destination" || -L "$destination" ]]; then
                echo "Skipped non-file: $destination" >&2
            fi
        done
        exit 0 ;;
    uninstall)
        for file in "${files[@]}" .zsh/starship.zsh .zsh; do
            destination="$target_home/$file"
            if [[ -L "$destination" && "$(readlink "$destination")" == "$repo_dir/$file" ]]; then
                echo "Unlink: $destination"
                unlink "$destination"
            fi
        done
        exit 0 ;;
    doctor)
        errors=0
        for file in "${files[@]}"; do
            if [[ ! -f "$repo_dir/$file" || ! "$target_home/$file" -ef "$repo_dir/$file" ]]; then
                echo "Missing or conflicting: $file"
                errors=1
            fi
        done
        for tool in zsh git; do
            command -v "$tool" >/dev/null || { echo "Missing: $tool"; errors=1; }
        done
        for tool in starship git-lfs direnv eza fzf zoxide shellcheck; do
            command -v "$tool" >/dev/null || echo "Optional tool missing: $tool"
        done
        for key in user.name user.email; do
            git config --global --includes --get "$key" >/dev/null || echo "Unset: $key"
        done
        if [[ -f "$target_home/.ssh/id_ed25519_sk" ]]; then
            for tool in python3 ykman ssh-copy-id ssh-keygen; do
                command -v "$tool" >/dev/null || echo "YubiKey tool missing: $tool"
            done
            if ! ssh -Q key 2>/dev/null | grep -Fxq 'sk-ssh-ed25519@openssh.com'; then
                echo "SSH client does not advertise Ed25519-SK"
            fi
            if [[ $OSTYPE == darwin* && $(command -v ssh) == /usr/bin/ssh ]]; then
                echo "Check FIDO support: Apple SSH precedes Homebrew SSH"
            fi
        fi
        if [[ -f "$target_home/.ssh/homelab-touch.pub" ]]; then
            socket="$target_home/Library/Containers/com.maxgoedjen.Secretive.SecretAgent/Data/socket.ssh"
            if ! SSH_AUTH_SOCK="$socket" ssh-add -L 2>/dev/null |
                awk 'NR==FNR {key=$2; next} key && $2==key {found=1} END {exit !found}' "$target_home/.ssh/homelab-touch.pub" -; then
                echo "Secretive agent unavailable or Homelab key missing"
            fi
        fi
        if ! ssh-add -l >/dev/null 2>&1; then
            echo "No identities available via SSH_AUTH_SOCK"
        fi
        if printf '%s\n' "$PATH" | tr ':' '\n' | sort | uniq -d | grep -q .; then
            echo "Duplicate PATH entries"
        fi
        if [[ $errors == 0 ]]; then echo "All files and required tools present"; fi
        exit "$errors" ;;
esac

# Preflight the complete request before creating directories or links.
conflicts=0
for file in "${files[@]}"; do
    source="$repo_dir/$file"
    destination="$target_home/$file"
    if [[ ! -f "$source" ]]; then
        printf 'Missing source: %s\n' "$source" >&2
        conflicts=1
        continue
    fi
    if [[ "$destination" -ef "$source" ]]; then
        continue
    fi
    if [[ -e "$destination" || -L "$destination" ]]; then
        printf 'Conflict: %s (move or back it up before installing)\n' "$destination" >&2
        conflicts=1
    fi
    parent="$(dirname -- "$destination")"
    while [[ "$parent" != "/" && ! -d "$parent" ]]; do
        if [[ -e "$parent" || -L "$parent" ]]; then
            printf 'Not a directory: %s\n' "$parent" >&2
            conflicts=1
            break
        fi
        parent="$(dirname -- "$parent")"
    done
done
if [[ "$conflicts" -ne 0 ]]; then
    printf 'No changes made. Resolve the conflicts and retry.\n' >&2
    exit 1
fi

for file in "${files[@]}"; do
    source="$repo_dir/$file"
    destination="$target_home/$file"
    if [[ "$destination" -ef "$source" ]]; then
        printf 'Already installed: %s\n' "$destination"
        continue
    fi
    printf 'Link: %s -> %s\n' "$destination" "$source"
    if [[ "$dry_run" == false ]]; then
        parent="$(dirname -- "$destination")"
        if [[ ! -d "$parent" && "$file" == .ssh/* ]]; then
            (umask 077; mkdir -p -- "$parent")
        else
            mkdir -p -- "$parent"
        fi
        ln -s -- "$source" "$destination"
    fi
done
