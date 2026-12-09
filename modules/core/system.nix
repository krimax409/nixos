{
  pkgs,
  systemStateVersion ? "24.05",
  ...
}:
{
  nix = {
    settings = {
      auto-optimise-store = true;
      experimental-features = [
        "nix-command"
        "flakes"
        "pipe-operators"
        "configurable-impure-env"
      ];
      # Часть бинарников (claude-code, openh264 для Discord) отдаёт 403 на
      # российские IP. Загрузки fixed-output derivation'ов (fetchurl и т.п.)
      # идут через прокси Throne; подстановки из cache.nixos.org это не трогает.
      # Если Throne не запущен, падают только локальные загрузки.
      impure-env = [
        "http_proxy=http://127.0.0.1:2080"
        "https_proxy=http://127.0.0.1:2080"
        "no_proxy=localhost,127.0.0.1,::1"
      ];
      substituters = [ "https://cache.nixos.org" ];
      trusted-public-keys = [
        "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
      ];
      max-jobs = "auto";
      cores = 0;
      connect-timeout = 5;
    };
  };

  environment.systemPackages = with pkgs; [
    wget
    git
    vscode
    codex
  ];

  fonts.fontconfig.defaultFonts = {
    sansSerif = [ "Noto Sans" ];
    serif = [ "Noto Serif" ];
    monospace = [ "Maple Mono" ];
    emoji = [ "Noto Color Emoji" ];
  };

  time.timeZone = "Europe/Moscow";
  i18n.defaultLocale = "en_US.UTF-8";
  nixpkgs.config.allowUnfree = true;
  system.stateVersion = systemStateVersion;
}
