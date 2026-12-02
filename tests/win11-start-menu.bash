#!/usr/bin/env bash

set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
defaults="$repo_root/configs/quickshell/win11-start-menu/defaults.json"

jq -e '
  .version == 2 and (.pinned | type == "array") and
  (.quickActions | map(.id) | index("power") != null) and
  (.powerActions | length > 0 and all(.[]; (.command | type) == "array"))
' "$defaults" >/dev/null

node --test "$repo_root/tests/win11-start-menu.test.cjs"

runner=${QMLTESTRUNNER:-qmltestrunner}
if command -v "$runner" >/dev/null; then
    QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software "$runner" -input "$repo_root/tests/tst_launcher_view.qml"
else
    printf 'QtTest skipped: set QMLTESTRUNNER to the Qt 6 qmltestrunner executable.\n' >&2
fi
