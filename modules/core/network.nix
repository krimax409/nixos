{ hostname, ... }:
{
  networking = {
    hostName = hostname;
    networkmanager.enable = true;
    nameservers = [
      "8.8.8.8"
      "8.8.4.4"
      "1.1.1.1"
    ];
    firewall = {
      enable = true;
      # SoundWire Server (modules/home/packages/gui.nix): звук с ПК на телефон.
      allowedTCPPorts = [
        59010
        59011
      ];
      allowedUDPPorts = [
        59010
        59011
      ];
    };
  };

  programs.throne = {
    enable = true;
    tunMode.enable = true;
  };
}
