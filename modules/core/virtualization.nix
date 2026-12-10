{
  lib,
  pkgs,
  systemName,
  username,
  ...
}:
let
  # На pc и laptop нет контейнеров, которые должны подниматься при загрузке:
  # Docker стартует по требованию через docker.socket (первая команда docker).
  # Локальный Skyvern поднимает и гасит DSH-бандл skyvern-local, а после него
  # останавливает и docker.service. desktop не проверен — там как раньше.
  dockerOnDemand = systemName == "pc" || systemName == "laptop";
in
{
  users.users.${username}.extraGroups = [
    "docker"
    "libvirtd"
  ];

  environment.systemPackages = with pkgs; [
    virt-manager
    virt-viewer
    spice
    spice-gtk
    spice-protocol
    virtio-win
    win-spice
  ];

  virtualisation = {
    docker = {
      enable = true;
      enableOnBoot = !dockerOnDemand;
    };

    libvirtd = {
      enable = true;
      qemu = {
        swtpm.enable = true;
      };
    };
    spiceUSBRedirection.enable = true;
  };
  services.spice-vdagentd.enable = true;

  # Разрешить группе docker останавливать простаивающий docker.service без
  # пароля (только этот юнит и только start/stop/restart).
  security.polkit.extraConfig = lib.mkIf dockerOnDemand ''
    polkit.addRule(function(action, subject) {
      if (action.id == "org.freedesktop.systemd1.manage-units" &&
          action.lookup("unit") == "docker.service" &&
          ["start", "stop", "restart"].indexOf(action.lookup("verb")) >= 0 &&
          subject.isInGroup("docker")) {
        return polkit.Result.YES;
      }
    });
  '';
}
