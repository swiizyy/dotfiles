#!/usr/bin/env bash
# Link individual files without overwriting existing configuration.
set -eu

repo_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
target_home="${HOME:?HOME must be set}"
dry_run=false
files=()

usage() {
    printf 'Usage: bash scripts/install.sh [--dry-run] [all|zsh|starship|ssh|warp|git|hushlogin ...]\n'
}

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
            mkdir -p -m 700 -- "$parent"
        else
            mkdir -p -- "$parent"
        fi
        ln -s -- "$source" "$destination"
    fi
done
