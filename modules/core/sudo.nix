{ username, ... }:
{
  # Осознанный компромисс: nixos-rebuild, systemctl и git работают через sudo
  # без пароля. Любой процесс от имени ${username} (в том числе AI-агенты)
  # может через них получить root — например, `sudo git -c core.pager=…` или
  # пересборкой из репозитория в $HOME. Остальное из wheel требует пароль.
  security.sudo = {
    enable = true;

    extraRules = [
      {
        users = [ username ];
        commands =
          map
            (command: {
              inherit command;
              options = [ "NOPASSWD" ];
            })
            [
              "/run/current-system/sw/bin/nixos-rebuild"
              "/run/current-system/sw/bin/git"
              "/run/current-system/sw/bin/systemctl"
            ];
      }
    ];

    extraConfig = ''
      Defaults env_keep += "LOCALE_ARCHIVE"
      Defaults env_keep += "NIXOS_INSTALL_BOOTLOADER"
      Defaults timestamp_timeout=15
    '';
  };
}
