{
  config,
  options,
  pkgs,
  lib,
  ...
}:
let
  discordPackage = config.programs.nixcord.finalPackage.discord;

  # Discord проверяет имя и SHA-256 распакованной библиотеки.
  openh264Version = "2.7.0";
  openh264Abi = "8";
  openh264Filename = "libopenh264-${openh264Version}-linux64.${openh264Abi}.so";

  openh264-discord = pkgs.stdenvNoCC.mkDerivation {
    pname = "openh264-discord";
    version = openh264Version;

    src = pkgs.fetchurl {
      url = "https://ciscobinary.openh264.org/${openh264Filename}.bz2";
      hash = "sha256-RK0N0sWvK6yE0m+J8utOJocIuHOTI9FdM4N/ciHOSYA=";
    };

    nativeBuildInputs = [ pkgs.bzip2 ];

    dontUnpack = true;

    installPhase = ''
      runHook preInstall

      mkdir -p "$out"
      bunzip2 -c "$src" > "$out/${openh264Filename}"
      chmod 644 "$out/${openh264Filename}"

      runHook postInstall
    '';

    meta = with lib; {
      description = "Cisco OpenH264 binary for Discord H.264 video decoding";
      homepage = "https://www.openh264.org/";
      # Cisco binary distribution: BSD-2-Clause + AVC/H.264 Patent Portfolio License
      # См. https://www.openh264.org/faq.html
      license = licenses.bsd2;
      platforms = [ "x86_64-linux" ];
    };
  };
in
{
  # Own the user-level entry, which takes precedence over profile desktop entries.
  xdg.dataFile."applications/discord-canary.desktop".source =
    pkgs.runCommand "discord-canary.desktop" { }
      ''
        substitute "${discordPackage}/share/applications/discord-canary.desktop" "$out" \
          --replace-fail 'Exec=discord-canary ' 'Exec=${lib.getExe' discordPackage "discord-canary"} '
      '';

  # Equicord/Nixcord is the only Discord client installed here.
  # Keep the normal emoji set: no external Apple Emoji CSS/theme is loaded.
  programs.nixcord = {
    enable = true;
    config = {
      useQuickCss = false;
      plugins = {
        callTimer.enable = true;
        messageLogger = {
          enable = true;
          ignoreBots = false;
        };
        messageLoggerEnhanced = {
          enable = true;
          saveMessages = true;
        };
        translate = {
          enable = true;
          receivedOutput = "ru";
        };
      };
    };
    discord = {
      package = options.programs.nixcord.discord.package.default.overrideAttrs (old: {
        stageModules = pkgs.writeShellScript "discord-stage-with-openh264" ''
          set -e
          profile="''${DISCORD_USER_DATA_DIR:-''${XDG_CONFIG_HOME:-$HOME/.config}}/discordcanary"
          ${lib.getExe' pkgs.coreutils "install"} -CDTm644 \
            ${openh264-discord}/${openh264Filename} \
            "$profile/discord_asset_cache/openh264/${openh264Filename}"
          exec ${old.stageModules} "$@"
        '';
      });
      settings = {
        enableHardwareAcceleration = true;
        openH264Enabled = true;
      };
      branches = [ "canary" ];
      commandLineArgs = [ "--proxy-server=http://127.0.0.1:2080" ];
      equicord.enable = true;
      # Штатный загрузчик передаёт проверяемый OpenH264 pin в desktop core.
      openASAR.enable = false;
      krisp.enable = true;
    };
  };
}
