#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
package=.#nixosConfigurations.pc.config.home-manager.users.k.programs.nixcord.finalPackage.discord
app=$(nix build --no-link --no-write-lock-file --print-out-paths "$package")
stage=$(nix eval --no-write-lock-file --raw "$package.stageModules")
profile=$(mktemp -d)
trap 'rm -rf -- "$profile"' EXIT

codec="$profile/discordcanary/discord_asset_cache/openh264/libopenh264-2.7.0-linux64.8.so"
mkdir -p "$(dirname "$codec")"
ln -s "$profile/old-home-manager-link" "$codec"
DISCORD_USER_DATA_DIR="$profile" "$stage" "$app/opt/DiscordCanary/modules"

if [[ ! -f "$codec" || -L "$codec" ]]; then
  echo 'FAIL: Canary must stage OpenH264 as a regular file, not a symlink' >&2
  exit 1
fi
printf '%s  %s\n' 1522f873a482923c5ec018a4415e1866898197528828c50f90fd300c94620df3 "$codec" | sha256sum --check
