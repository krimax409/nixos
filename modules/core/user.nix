{
  pkgs,
  inputs,
  username,
  host,
  hostname,
  systemName,
  hyprlandEnabled ? false,
  configRoot,
  homeStateVersion ? "24.05",
  ...
}:
{
  imports = [ inputs.home-manager.nixosModules.home-manager ];
  home-manager = {
    backupFileExtension = "backup";
    useUserPackages = true;
    useGlobalPkgs = true;
    extraSpecialArgs = {
      inherit
        configRoot
        inputs
        username
        host
        hostname
        systemName
        hyprlandEnabled
        ;
    };
    users.${username} = {
      imports = [
        ./../home
        inputs.noctalia.homeModules.default
        inputs.nixcord.homeModules.nixcord
      ];
      home.username = "${username}";
      home.homeDirectory = "/home/${username}";
      home.stateVersion = homeStateVersion;
      programs.home-manager.enable = true;

      # Автоматическая очистка старых backup файлов перед активацией
      home.activation.cleanupBackups = {
        before = [ "checkLinkTargets" ];
        after = [ ];
        data = ''
          echo "Cleaning up old backup files..."
          find /home/${username} -maxdepth 1 -type f \( -name "*.backup" -o -name "*.hm-bak-*" \) -delete 2>/dev/null || true
        '';
      };
    };
  };

  users.users.${username} = {
    isNormalUser = true;
    uid = 1000;
    description = "${username}";
    extraGroups = [
      "networkmanager"
      "wheel"
      "i2c"
    ];
    shell = pkgs.zsh;
    openssh.authorizedKeys.keyFiles =
      if host == "desktop" then [ ./../../keys/k.pub ] else [ ./../../keys/desktop.pub ];
  };
  systemd.services."home-manager-${username}" = {
    requires = [ "user@1000.service" ];
    after = [ "user@1000.service" ];
  };

  nix.settings.allowed-users = [ "${username}" ];
}
