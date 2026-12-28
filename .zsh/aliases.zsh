# Alias
# ---
#
# Prefer the VS Code CLI when installed; use the macOS app as a fallback.
if [[ "$OSTYPE" == darwin* ]] && ! command -v code >/dev/null 2>&1; then
  alias code="open -a 'Visual Studio Code'"
fi

alias gprj='cd "$HOME/Projects"'

if command -v eza >/dev/null 2>&1; then
  alias eza="eza --icons=auto"
  alias ls="eza --icons --group-directories-first"
  alias ll="eza --icons --group-directories-first -l"
else
  alias ll='ls -lh'
fi
alias grep='grep --color=auto'
