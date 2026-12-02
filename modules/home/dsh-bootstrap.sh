parent="$HOME/PROJECTS"
dest="$parent/DSH"
if [[ -e "$dest" || -L "$dest" ]]; then exit 0; fi

mkdir -p -- "$parent"
staging=$(mktemp -d -- "$parent/.dsh-clone.XXXXXXXX")
trap 'rm -rf -- "$staging"' EXIT
export GIT_TERMINAL_PROMPT=0
export GIT_SSH_COMMAND='ssh -o BatchMode=yes -o StrictHostKeyChecking=yes -o ConnectTimeout=8'
if [[ -z ${SSH_AUTH_SOCK:-} && -S "$HOME/.bitwarden-ssh-agent.sock" ]]; then
  export SSH_AUTH_SOCK="$HOME/.bitwarden-ssh-agent.sock"
fi

if ! timeout --kill-after=5s 90s git clone --single-branch --branch krimax/web -- \
  git@github.com:krimax409/dsh.git "$staging/DSH"; then
  printf '%s\n' 'DSH bootstrap: clone unavailable; skipping.' >&2
  exit 0
fi

git -C "$staging/DSH" remote add upstream https://github.com/deepseek-ai/deepseek-harness.git
git -C "$staging/DSH" remote set-url --push upstream DISABLED
mv -nT -- "$staging/DSH" "$dest"
