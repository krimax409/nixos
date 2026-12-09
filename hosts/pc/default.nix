{ lib, pkgs, ... }:
let
  proxyHost = "127.0.0.1";
  proxyPort = "2080";
  proxyAddress = "${proxyHost}:${proxyPort}";
  socat = lib.getExe pkgs.socat;
  antigravityCallback = pkgs.writeShellScript "antigravity-oauth-callback" ''
    exec ${pkgs.util-linux}/bin/nsenter --target "$1" --user --net --preserve-credentials -- \
      ${socat} STDIO "TCP4:127.0.0.1:$2"
  '';
  antigravityOpen = pkgs.writeShellScriptBin "xdg-open" ''
    case "''${1-}" in
      http://*|https://*)
        ${lib.getExe pkgs.python3} - "$1" "''${ANTIGRAVITY_NAMESPACE_PID:?}" <<'PY' || exit
    import subprocess
    import sys
    from urllib.parse import parse_qs, urlsplit

    url = urlsplit(sys.argv[1])
    if url.scheme != "https" or url.netloc != "accounts.google.com":
        sys.exit(0)
    redirects = parse_qs(url.query).get("redirect_uri", [])
    if len(redirects) != 1:
        sys.exit(0)
    callback = urlsplit(redirects[0])
    port = callback.port
    if (callback.scheme != "http" or callback.hostname not in ("localhost", "127.0.0.1")
            or callback.username is not None or callback.path != "/oauth-callback"
            or port is None or not 1024 <= port <= 65535 or port == ${proxyPort}):
        sys.exit(0)

    pid = int(sys.argv[2])
    unit = f"antigravity-oauth-{pid}-{port}.service"
    systemctl = "${pkgs.systemd}/bin/systemctl"
    if subprocess.run([systemctl, "--user", "is-active", "--quiet", unit]).returncode != 0:
        # The user manager runs on the host, where the browser connects to loopback.
        subprocess.run([
            "${pkgs.systemd}/bin/systemd-run", "--user", "--quiet", "--collect", f"--unit={unit}",
            "--property=Type=exec", "--property=RuntimeMaxSec=10min", "${socat}",
            f"TCP4-LISTEN:{port},bind=127.0.0.1,reuseaddr,fork",
            f"EXEC:${antigravityCallback} {pid} {port}",
        ], check=True)
    PY
        # The desktop portal opens the URL outside Antigravity's network namespace.
        exec ${pkgs.glib}/bin/gdbus call --session \
          --dest org.freedesktop.portal.Desktop \
          --object-path /org/freedesktop/portal/desktop \
          --method org.freedesktop.portal.OpenURI.OpenURI "" "$1" '{}' >/dev/null
        ;;
    esac
    exec ${pkgs.xdg-utils}/bin/xdg-open "$@"
  '';
  antigravityIde =
    (pkgs.antigravity-ide.override {
      commandLineArgs = lib.escapeShellArgs [
        "--proxy-server=socks5://${proxyAddress}"
        "--disable-quic"
        "--force-webrtc-ip-handling-policy=disable_non_proxied_udp"
      ];
    }).overrideAttrs
      (prev: {
        preFixup = prev.preFixup + ''
          # Throne exposes HTTP CONNECT on the same port for CLI tools and the agent.
          gappsWrapperArgs+=(
            --set HTTP_PROXY http://${proxyAddress}
            --set HTTPS_PROXY http://${proxyAddress}
            --set http_proxy http://${proxyAddress}
            --set https_proxy http://${proxyAddress}
            --set ALL_PROXY socks5h://${proxyAddress}
            --set all_proxy socks5h://${proxyAddress}
            --set NO_PROXY localhost,127.0.0.1,::1
            --set no_proxy localhost,127.0.0.1,::1
          )
        '';
      });
  antigravityInNamespace = pkgs.writeShellScript "antigravity-in-namespace" ''
    set -eu
    export ANTIGRAVITY_NAMESPACE_PID=$$
    export PATH=${antigravityOpen}/bin:$PATH
    ${socat} TCP4-LISTEN:${proxyPort},bind=${proxyHost},reuseaddr,fork \
      UNIX-CONNECT:"$ANTIGRAVITY_PROXY_DIR/proxy.sock" &
    relay=$!
    trap 'kill "$relay" 2>/dev/null || true; wait "$relay" 2>/dev/null || true' EXIT
    for ((attempt = 0; attempt < 50; attempt++)); do
      if ( : > /dev/tcp/${proxyHost}/${proxyPort} ) 2>/dev/null; then
        break
      fi
      sleep 0.02
    done
    if ((attempt == 50)); then
      echo 'Antigravity could not start its local proxy bridge.' >&2
      exit 1
    fi
    # The upstream CLI detaches its GUI unless --verbose is set.
    ${lib.getExe antigravityIde} --verbose "$@"
  '';
  antigravityLauncher = pkgs.writeShellScriptBin "antigravity-ide" ''
    set -eu
    runtimeDir="$(realpath -- "''${XDG_RUNTIME_DIR:?}")"
    ANTIGRAVITY_PROXY_DIR="$(mktemp -d "$runtimeDir/antigravity.XXXXXXXX")"
    export ANTIGRAVITY_PROXY_DIR
    ${socat} UNIX-LISTEN:"$ANTIGRAVITY_PROXY_DIR/proxy.sock",fork TCP4:${proxyAddress} &
    relay=$!
    cleanup() {
      kill "$relay" 2>/dev/null || true
      wait "$relay" 2>/dev/null || true
      rm -rf -- "$ANTIGRAVITY_PROXY_DIR"
    }
    trap cleanup EXIT
    for ((attempt = 0; attempt < 50; attempt++)); do
      if [[ -S "$ANTIGRAVITY_PROXY_DIR/proxy.sock" ]]; then
        ${lib.getExe pkgs.bubblewrap} --die-with-parent --unshare-net \
          --bind / / --dev-bind /dev /dev -- ${antigravityInNamespace} "$@"
        exit
      fi
      sleep 0.02
    done
    echo 'Antigravity could not open its socket to Throne.' >&2
    exit 1
  '';
  antigravity =
    pkgs.runCommand "antigravity-ide-proxied-${antigravityIde.version}"
      {
        inherit (antigravityIde) pname version;
      }
      ''
        mkdir -p "$out"
        ln -s ${antigravityLauncher}/bin "$out/bin"
        ln -s ${antigravityIde}/share "$out/share"
      '';
in
{
  imports = [
    ./hardware-configuration.nix
    ./dsh-origin.nix
    ./../../modules/core
    ./../../modules/core/bootloader.nix
    ./../../modules/core/nvidia.nix
    ./../../modules/core/virtualization.nix
  ];

  # Firmware boot entry "Linux Boot Manager" (systemd-boot) is pinned first in
  # the BIOS; Windows lives on the XPG disk and is picked from the firmware boot
  # menu. Secure Boot is disabled in the firmware on this box.
  boot.loader = {
    timeout = 5;
    systemd-boot = {
      enable = true;
      configurationLimit = 10;
    };
  };

  # Static LAN address (the box was 192.168.1.250 under Proxmox; SSH and
  # backups refer to it). Matched by MAC so renamed NICs keep the address.
  networking.networkmanager.ensureProfiles.profiles.lan-static = {
    connection = {
      id = "lan-static";
      type = "ethernet";
      autoconnect = true;
      autoconnect-priority = 100;
    };
    ethernet.mac-address = "34:5A:60:BE:B3:A3";
    ipv4 = {
      method = "manual";
      address1 = "192.168.1.250/24,192.168.1.1";
      dns = "192.168.1.1;";
    };
    ipv6.method = "auto";
  };

  # Remote administration from `desktop`: its key for k, and key-only root
  # login (wheel sudo needs a password for anything but rebuild/systemctl,
  # so `nixos-rebuild --target-host root@pc` is the deploy path).
  users.users.k.openssh.authorizedKeys.keyFiles = [ ./../../keys/desktop-local.pub ];
  users.users.root.openssh.authorizedKeys.keyFiles = [ ./../../keys/desktop-local.pub ];
  services.openssh.settings.PermitRootLogin = lib.mkForce "prohibit-password";

  # RTX 4070 Ti SUPER (Ada): NVIDIA рекомендует открытые модули ядра.
  hardware.nvidia.open = true;

  # Монитор обычно подключён к HDMI материнской платы (AMD iGPU Raphael), и
  # Hyprland рисует на нём, а RTX остаётся для CUDA и игр. PRIME offload даёт
  # команду `nvidia-offload <cmd>` для OpenGL-приложений; Vulkan/DXVK (Steam,
  # Proton) и CUDA сами выбирают дискретную карту.
  hardware.nvidia.prime = {
    offload = {
      enable = true;
      enableOffloadCmd = true;
    };
    amdgpuBusId = "PCI:120:0:0"; # 78:00.0
    nvidiaBusId = "PCI:1:0:0"; # 01:00.0
  };

  # UWSM подгружает этот файл перед запуском Hyprland. Если монитор висит на
  # HDMI iGPU — композитор работает только на AMD (144 Гц — предел этого
  # HDMI-режима), иначе на RTX через DisplayPort с 155 Гц. Значение с `@` нельзя
  # класть в environment.sessionVariables: pam_env воспринимает `@` как
  # подстановку и ругается.
  home-manager.users.k.xdg.configFile."uwsm/env-hyprland".text = ''
    HYPRLAND_MONITOR_MODE=2560x1440@155
    if pc_amd_drm=$(readlink -e /dev/dri/by-path/pci-0000:78:00.0-card); then
        for pc_hdmi_status in /sys/class/drm/"''${pc_amd_drm##*/}"-HDMI-A-*/status; do
            [ -r "$pc_hdmi_status" ] && [ "$(cat "$pc_hdmi_status")" = connected ] || continue
            export AQ_DRM_DEVICES="$pc_amd_drm"
            HYPRLAND_MONITOR_MODE=2560x1440@144
            break
        done
    fi
    export HYPRLAND_MONITOR_MODE
    unset pc_amd_drm pc_hdmi_status
  '';

  home-manager.users.k.home.packages = [
    (pkgs.callPackage ../../pkgs/artcraft-launcher.nix { })
    antigravity
  ];

  home-manager.users.k.xdg.mimeApps.defaultApplications."x-scheme-handler/antigravity-ide" = [
    "antigravity-ide-url-handler.desktop"
  ];

  home-manager.users.k.systemd.user.services.easycliproxyapi.Service.Environment = lib.mkAfter [
    "GDK_BACKEND=x11"
    "WEBKIT_DISABLE_DMABUF_RENDERER=1"
  ];

  environment.systemPackages = with pkgs; [ stress-ng ];

  powerManagement.cpuFreqGovernor = "performance";
}
