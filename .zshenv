# Keep PATH entries unique across nested shells.
typeset -U path PATH
path+=("$HOME/.local/bin" "$HOME/.cargo/bin")
export PATH

# NVM directory
export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"

export EDITOR="${EDITOR:-nano}"
