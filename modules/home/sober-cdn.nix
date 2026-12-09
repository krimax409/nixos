{
  lib,
  pkgs,
  systemName,
  ...
}:

let
  # Roblox answers tr.rbxcdn.com with a bare CNAME and no address on some
  # networks, so Sober renders empty game tiles and avatars
  # (HttpError: DnsResolve in ~/.var/app/org.vinegarhq.Sober/.../logs).
  # The same CDN answers on trak.rbxcdn.com, so resolve that per launch and show
  # the result to this Flatpak launch only, inside a private mount namespace.
  # When the normal answer works again the wrapper runs plain `flatpak run`.
  flatpak = "${pkgs.flatpak}/bin/flatpak";

  overlay = pkgs.writeShellScript "sober-hosts-overlay" ''
    set -euo pipefail
    monitor=$1
    ips=$2
    shift 2

    # Flatpak creates this on its first run of the session; do it ourselves so
    # the very first launch after boot is covered too.
    ${pkgs.coreutils}/bin/mkdir -p "$(${pkgs.coreutils}/bin/dirname -- "$monitor")"
    if [[ ! -s $monitor ]]; then
      ${pkgs.coreutils}/bin/cp -- /etc/hosts "$monitor"
    fi

    tmp=$(${pkgs.coreutils}/bin/mktemp "''${XDG_RUNTIME_DIR:?}/sober-hosts.XXXXXXXX")
    [[ $tmp == "$XDG_RUNTIME_DIR"/sober-hosts.* && "$(${pkgs.coreutils}/bin/realpath -- "$tmp")" == "$tmp" ]]
    trap '${pkgs.coreutils}/bin/rm -f -- "$tmp"' EXIT

    {
      ${pkgs.coreutils}/bin/tee < "$monitor"
      printf '\n'
      while IFS= read -r ip; do printf '%s tr.rbxcdn.com\n' "$ip"; done <<< "$ips"
    } > "$tmp"

    ${pkgs.util-linux}/bin/mount -i --bind "$tmp" "$monitor"
    ${pkgs.coreutils}/bin/rm -- "$tmp"
    trap - EXIT
    exec ${pkgs.util-linux}/bin/setpriv --inh-caps=-all --ambient-caps=-all --bounding-set=-all \
      ${flatpak} run "$@"
  '';

  sober-with-cdn = pkgs.writeShellScriptBin "sober-with-cdn" ''
    set -euo pipefail
    monitor=''${XDG_RUNTIME_DIR:?}/.flatpak-helper/monitor/hosts

    if ${pkgs.coreutils}/bin/timeout 3 ${pkgs.getent}/bin/getent ahosts tr.rbxcdn.com >/dev/null 2>&1; then
      exec ${flatpak} run "$@"
    fi

    ips=$(
      ${pkgs.coreutils}/bin/timeout 3 ${pkgs.getent}/bin/getent ahostsv4 trak.rbxcdn.com \
        | ${pkgs.coreutils}/bin/cut -d' ' -f1 \
        | ${pkgs.coreutils}/bin/sort -u
    ) || ips=

    if [[ -z $ips ]] \
      || ! ${pkgs.util-linux}/bin/unshare --map-current-user --mount --keep-caps \
        ${pkgs.coreutils}/bin/true 2>/dev/null; then
      exec ${flatpak} run "$@"
    fi

    exec ${pkgs.util-linux}/bin/unshare --map-current-user --mount --propagation private --keep-caps \
      ${overlay} "$monitor" "$ips" "$@"
  '';

  desktopItem = pkgs.makeDesktopItem {
    name = "org.vinegarhq.Sober";
    desktopName = "Sober";
    genericName = "Roblox Player";
    comment = "Play, chat & explore on Roblox";
    icon = "org.vinegarhq.Sober";
    categories = [
      "GNOME"
      "GTK"
      "Game"
    ];
    keywords = [
      "roblox"
      "vinegar"
      "game"
      "gaming"
      "social"
      "experience"
      "launcher"
    ];
    mimeTypes = [
      "x-scheme-handler/roblox"
      "x-scheme-handler/roblox-player"
    ];
    terminal = false;
    prefersNonDefaultGPU = true;
    singleMainWindow = true;
    exec = "${lib.getExe sober-with-cdn} --branch=stable --arch=x86_64 --command=sober --file-forwarding org.vinegarhq.Sober -- @@u %u @@";
    actions.open-settings = {
      name = "Settings";
      exec = "${lib.getExe sober-with-cdn} --branch=stable --arch=x86_64 --command=sober org.vinegarhq.Sober config";
    };
    extraConfig = {
      "X-Flatpak" = "org.vinegarhq.Sober";
      "X-Flatpak-Tags" = "proprietary";
    };
  };
in
lib.mkIf (systemName == "pc") {
  home.packages = [ sober-with-cdn ];

  # XDG_DATA_HOME beats Flatpak's own export in XDG_DATA_DIRS.
  xdg.dataFile."applications/org.vinegarhq.Sober.desktop".source =
    "${desktopItem}/share/applications/org.vinegarhq.Sober.desktop";
}
