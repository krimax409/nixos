{
  inputs,
  config,
  username,
  ...
}:
{
  sops.defaultSopsFile = ../../secrets/common.yaml;
  sops.age.keyFile = "/home/${username}/.config/sops/age/keys.txt";

  sops.secrets.twentyfirst-api-key = {
    owner = username;
    group = "users";
    mode = "0400";
    format = "yaml";
    key = "TWENTYFIRST_API_KEY";
  };

  sops.templates."kimi-mcp.env" = {
    owner = username;
    group = "users";
    mode = "0400";
    path = "/run/secrets/kimi-mcp.env";
    content = ''
      KIMI_21ST_API_KEY=${config.sops.placeholder.twentyfirst-api-key}
    '';
  };
  imports = [
    inputs.sops-nix.nixosModules.sops
    ./envfs.nix
    ./hermes-discord-backup.nix
    ./flatpak.nix
    ./hardware.nix
    ./memory.nix
    ./network.nix
    ./nh.nix
    ./niri.nix
    ./nixos-config-link.nix
    ./pipewire.nix
    ./program.nix
    ./security.nix
    ./services.nix
    ./steam.nix
    ./sudo.nix
    ./system.nix
    ./tailscale.nix
    ./user.nix
  ];
}
