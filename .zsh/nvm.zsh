# Load NVM only when a Node command is first used.
if [[ -s "$NVM_DIR/nvm.sh" ]]; then
  _nvm_load() {
    unfunction nvm node npm npx
    source "$NVM_DIR/nvm.sh" || return
    if [[ -s "$NVM_DIR/bash_completion" ]]; then
      source "$NVM_DIR/bash_completion"
    fi
    unfunction _nvm_load
  }
  nvm() { _nvm_load && nvm "$@"; }
  node() { _nvm_load && node "$@"; }
  npm() { _nvm_load && npm "$@"; }
  npx() { _nvm_load && npx "$@"; }
fi