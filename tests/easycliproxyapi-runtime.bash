#!/usr/bin/env bash
set -euo pipefail

launcher=${1:?pass the easycliproxyapi package output}
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT
export XDG_DATA_HOME="$root/data" CAPTURE="$root/library-path"
export LD_LIBRARY_PATH=/fixture/older-libraries
export NIX_LD_LIBRARY_PATH=/fixture/older-nix-ld-libraries
mkdir -p "$XDG_DATA_HOME/easycliproxyapi/payload"
cat > "$XDG_DATA_HOME/easycliproxyapi/payload/EasyCLIProxyAPI" <<'EOF'
#!/bin/sh
printf '%s\n%s' "${LD_LIBRARY_PATH-}" "${NIX_LD_LIBRARY_PATH-}" > "$CAPTURE"
EOF
chmod +x "$XDG_DATA_HOME/easycliproxyapi/payload/EasyCLIProxyAPI"
"$launcher/bin/easycliproxyapi"
mapfile -t library_paths < "$CAPTURE"
if [[ -n "${library_paths[0]}" ]]; then
  printf 'LD_LIBRARY_PATH leaked into the GUI/updater environment\n' >&2
  exit 1
fi
if [[ "${library_paths[1]}" != *webkitgtk* || "${library_paths[1]}" != *harfbuzz* ]]; then
  printf 'NIX_LD_LIBRARY_PATH does not contain all GUI runtime libraries\n' >&2
  exit 1
fi
printf 'PASS: updater children get complete GTK/WebKit runtime libraries through NIX_LD_LIBRARY_PATH only\n'
