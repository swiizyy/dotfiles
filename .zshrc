[[ -f ~/.zsh/aliases.zsh ]] && source ~/.zsh/aliases.zsh
[[ -r ~/.zsh/ssh.zsh ]] && source ~/.zsh/ssh.zsh
[[ -f ~/.zsh/functions.zsh ]] && source ~/.zsh/functions.zsh
[[ -f ~/.zsh/nvm.zsh ]] && source ~/.zsh/nvm.zsh
[[ -f ~/.zsh/package-manager.zsh ]] && source ~/.zsh/package-manager.zsh

# Load Starship
if command -v starship >/dev/null 2>&1; then
  eval "$(starship init zsh)"
fi

# Load Direnv
if command -v direnv >/dev/null 2>&1; then
  eval "$(direnv hook zsh)"
fi

if [[ -o interactive && -r ~/.zsh/history.zsh ]]; then
  source ~/.zsh/history.zsh
fi
if [[ -r ~/.zshrc.local ]]; then
  source ~/.zshrc.local
fi
if [[ -o interactive && -r ~/.zsh/integrations.zsh ]]; then
  source ~/.zsh/integrations.zsh
fi
