#!/usr/bin/env bash
set -euo pipefail

script=$(realpath "$(dirname "$0")/../modules/home/dsh-bootstrap.sh")
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
export HOME="$fixture/home" PATH="$fixture/bin:$PATH" TRACE="$fixture/trace"
mkdir -p "$fixture/bin" "$HOME/PROJECTS"

cat > "$fixture/bin/git" <<'SH'
#!/usr/bin/env bash
set -eu
case "$1" in
  clone)
    [[ $GIT_TERMINAL_PROMPT == 0 && $GIT_SSH_COMMAND == *BatchMode=yes* ]]
    [[ "$*" == *'--branch krimax/web -- git@github.com:krimax409/dsh.git '* ]]
    printf '%s\n' clone >> "$TRACE"
    mkdir -p -- "${@: -1}"
    touch -- "${@: -1}/cloned"
    if [[ $MODE == failure ]]; then exit 128; fi
    if [[ $MODE == race ]]; then
      mkdir -- "$HOME/PROJECTS/DSH"
      touch -- "$HOME/PROJECTS/DSH/existing"
    fi
    ;;
  -C) printf '%s\n' "${*:3}" >> "$TRACE" ;;
  *) exit 2 ;;
esac
SH
chmod +x "$fixture/bin/git"

export MODE=success
bash "$script" || { printf 'Bootstrap failed with a successful clone fixture\n' >&2; exit 1; }
dest="$HOME/PROJECTS/DSH"
test -f "$dest/cloned"
grep -Fxq 'remote add upstream https://github.com/deepseek-ai/deepseek-harness.git' "$TRACE"
grep -Fxq 'remote set-url --push upstream DISABLED' "$TRACE"

: > "$TRACE"
bash "$script"
test ! -s "$TRACE"
test -f "$dest/cloned"
rm -r -- "$dest"

ln -s "$HOME/nonexistent" "$dest"
bash "$script"
test ! -s "$TRACE"
test -L "$dest"
rm -- "$dest"

export MODE=failure
bash "$script"
test ! -e "$dest"
shopt -s nullglob
staged=("$HOME/PROJECTS/".dsh-clone.*)
test ${#staged[@]} -eq 0

export MODE=race
bash "$script"
test -f "$dest/existing"
test ! -e "$dest/cloned"
staged=("$HOME/PROJECTS/".dsh-clone.*)
test ${#staged[@]} -eq 0

printf '%s\n' 'PASS: clone, no-op, missing access, and concurrent destination'
