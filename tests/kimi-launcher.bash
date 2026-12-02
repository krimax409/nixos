#!/usr/bin/env bash
set -euo pipefail

launcher=${1:?pass the Kimi launcher package output}
expected='@moonshot-ai/kimi-code@2.7.3'
script="$launcher/bin/kimi"

if ! grep -Fq -- "$expected" "$script"; then
  printf 'Kimi launcher does not pin %s\n' "$expected" >&2
  exit 1
fi

if grep -Fq -- '@moonshot-ai/kimi-code@latest' "$script"; then
  printf 'Kimi launcher still follows the mutable latest tag\n' >&2
  exit 1
fi

printf 'PASS: Kimi Nix launcher pins Kimi Code 2.7.3\n'
