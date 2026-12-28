# Show one literal alias per Host block. Leave pattern matching to OpenSSH.
ss-list() {
  local file
  local -a configs
  for file in ~/.ssh/config ~/.ssh/config.local ~/.ssh/config.d/*.conf(N); do
    [[ -r $file ]] && configs+=("$file")
  done
  (( $#configs )) || return 1
  awk 'tolower($1)=="host" && $2 ~ /^[a-zA-Z0-9_][a-zA-Z0-9_.+-]*$/ && !seen[$2]++ {print $2}' "${configs[@]}"
}

_ss_pick() {
  ss-list | fzf --height=40% --reverse --prompt='SSH > '
}

ss() {
  local target=$1
  if (( ! $# )); then
    target=$(_ss_pick) || return
    set -- "$target"
  fi
  command ssh "$@"
}

if [[ -o interactive ]] && (( $+commands[fzf] )); then
  _ss_widget() {
    local target
    target=$(_ss_pick) && LBUFFER+="ssh ${(q)target}"
    zle reset-prompt
  }
  zle -N _ss_widget
  bindkey '^G' _ss_widget
fi

yk-info() {
  command ykman info && command ykman fido info
}

_yk_prepare() {
  local key=$HOME/.ssh/id_ed25519_sk
  if [[ -e $key || -L $key || -e $key.pub || -L $key.pub ]]; then
    print -u2 'Existing SSH identity. Refusing to overwrite it.'
    return 1
  fi
  mkdir -p "$HOME/.ssh"
}

yk-setup() (
  umask 077
  _yk_prepare || return
  print 'Create a resident ssh:homelab credential. If it already exists, cancel and use yk-import.'
  command ssh-keygen -t ed25519-sk -O resident -O verify-required \
    -O application=ssh:homelab -C homelab -f "$HOME/.ssh/id_ed25519_sk"
)

# Check the complete OpenSSH public record, including the FIDO application.
_yk_public_key() {
  command python3 - "$1" <<'PYTHON'
import base64, sys
from pathlib import Path

lines = Path(sys.argv[1]).read_bytes().splitlines()
if len(lines) != 1:
    sys.exit(1)
fields = lines[0].split()
kind = b"sk-ssh-ed25519@openssh.com"
if len(fields) < 2 or fields[0] != kind:
    sys.exit(1)
try:
    blob = base64.b64decode(fields[1], validate=True)
except ValueError:
    sys.exit(1)

def field(value):
    return len(value).to_bytes(4, "big") + value

prefix = field(kind) + (32).to_bytes(4, "big")
suffix = field(b"ssh:homelab")
sys.exit(not (blob.startswith(prefix) and len(blob) == len(prefix) + 32 + len(suffix)
              and blob.endswith(suffix)))
PYTHON
}

yk-import() (
  umask 077
  _yk_prepare || return
  command -v python3 >/dev/null || { print -u2 "Python 3 required"; return 1; }
  local dir pub key=$HOME/.ssh/id_ed25519_sk
  dir=$(mktemp -d "$HOME/.ssh/import.XXXXXXXX") || return
  trap 'command rm -rf -- "$dir"' EXIT
  cd "$dir" || return
  command ssh-keygen -K || return
  local -a matches
  for pub in *.pub(N); do
    if _yk_public_key "$pub"; then
      matches+=("$pub")
    fi
  done
  if (( $#matches != 1 )); then
    print -u2 'Expected exactly one homelab Ed25519-SK identity.'
    return 1
  fi
  pub=$matches[1]
  ln "${pub%.pub}" "$key" || return
  if ! ln "$pub" "$key.pub"; then
    [[ "$key" -ef "${pub%.pub}" ]] && unlink "$key"
    return 1
  fi
)

yk-deploy() {
  local key=$HOME/.ssh/id_ed25519_sk
  [[ -f $key && -f $key.pub ]] || { print -u2 'Run yk-setup or yk-import first.'; return 1; }
  (( $# == 1 )) && [[ -n $1 && $1 != -* ]] || { print -u2 'Usage: yk-deploy HOST'; return 2; }
  _yk_public_key "$key.pub" || { print -u2 'Expected one ssh:homelab Ed25519-SK public key.'; return 1; }
  command ssh-copy-id -i "$key.pub" "$1"
}

_yk_connect() {
  local key=$HOME/.ssh/id_ed25519_sk
  [[ -n $1 && $1 != -* && -f $key ]] || return 2
  local count
  local -a tag
  # Skip the dual-identity Match block when testing the hardware key alone.
  if [[ -f $HOME/.ssh/homelab-touch.pub ]]; then
    tag=(-P yubikey)
  fi
  count=$(command ssh "${tag[@]}" -G -i "$key" "$1" | awk '$1=="identityfile"{n++} END{print n+0}')
  if [[ $count != 1 ]]; then
    print -u2 'Cannot isolate this key. Check IdentityFile directives.'
    return 1
  fi
  command ssh "${tag[@]}" -S none -o IdentityAgent=none -o IdentitiesOnly=yes \
    -o PreferredAuthentications=publickey -i "$key" "$@"
}

yk-test() {
  (( $# == 1 )) || { print -u2 'Usage: yk-test HOST'; return 2; }
  _yk_connect "$1" true
}

yk-ssh() {
  (( $# == 1 )) || { print -u2 'Usage: yk-ssh HOST'; return 2; }
  _yk_connect "$1"
}
