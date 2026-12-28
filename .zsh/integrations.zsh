autoload -Uz compinit
compinit -i

if (( $+commands[zoxide] )); then
  eval "$(zoxide init zsh)"
fi
if [[ -o zle && -t 0 ]] && (( $+commands[fzf] )); then
  eval "$(fzf --zsh 2>/dev/null)"
fi

# Load highlighting last, after other widgets.
for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
  for prefix in "${HOMEBREW_PREFIX:-/opt/homebrew}" /usr/local /usr; do
    if [[ -r "$prefix/share/$plugin/$plugin.zsh" ]]; then
      source "$prefix/share/$plugin/$plugin.zsh"
      break
    fi
  done
done
unset plugin prefix
