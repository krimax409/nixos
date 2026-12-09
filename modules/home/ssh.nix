{ config, lib, ... }:
let
  bitwardenSocket = "${config.home.homeDirectory}/.bitwarden-ssh-agent.sock";
  preferBitwardenAgent = ''
    if [[ -z "''${SSH_CONNECTION-}" && -S "${bitwardenSocket}" ]]; then
      export SSH_AUTH_SOCK="${bitwardenSocket}"
    fi
  '';
in
{
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    includes = [ "~/.ssh/config.local" ];

    settings = {
      "*" = {
        AddKeysToAgent = "1h";
        ControlMaster = "auto";
        ControlPath = "~/.ssh/control-%r@%h:%p";
        ControlPersist = "10m";
      };
      "colombino" = {
        HostName = "65.21.127.112";
        User = "webdev";
        IdentityFile = "~/.ssh/id_ed25519";
        ControlMaster = "no";
        ControlPath = "none";
        ControlPersist = "no";
        ServerAliveInterval = 15;
        ServerAliveCountMax = 3;
      };
      "github.com" = {
        HostName = "ssh.github.com";
        User = "git";
        Port = 443;
        IdentityFile = "~/.ssh/id_github";
        IdentitiesOnly = true;
      };
      "jump" = {
        HostName = "138.124.13.10";
        User = "root";
        IdentityFile = "~/.ssh/id_ed25519";
        IdentitiesOnly = true;
      };
      "politmine_backend" = {
        HostName = "144.76.36.70";
        Port = 1212;
        User = "politmine_backend";
        IdentityFile = "~/.ssh/id_ed25519";
        IdentitiesOnly = true;
        ProxyJump = "jump";
      };
      "politmine_frontend" = {
        HostName = "144.76.36.70";
        Port = 1212;
        User = "politmine_frontend";
        IdentityFile = "~/.ssh/id_ed25519";
        IdentitiesOnly = true;
        ProxyJump = "jump";
      };
      "hermes" = {
        HostName = "192.168.1.60";
        User = "hermes";
      };
      "krimax krimax-host" = {
        HostName = "192.168.1.96";
        User = "krimax";
      };
      "nepupa-host" = {
        HostName = "192.168.1.85";
        User = "nepupa";
      };
      # Агент не пробрасываем: root на сервере получил бы доступ ко всем ключам.
      "vpn1 vpn-server" = {
        HostName = "5.175.188.249";
        User = "root";
        ServerAliveInterval = 30;
        ServerAliveCountMax = 3;
        Compression = true;
      };
      "vpn-server-ipv6" = {
        HostName = "2a0f:85c1:b73:5d4::a";
        User = "root";
        ServerAliveInterval = 30;
        ServerAliveCountMax = 3;
        Compression = true;
      };
      "voidpack" = {
        HostName = "192.168.1.80";
        User = "void";
        PreferredAuthentications = "publickey,password";
        ServerAliveInterval = 30;
        ServerAliveCountMax = 3;
        Compression = true;
      };
    };
  };

  home.file.".ssh/config".force = true;

  home.activation.materializeSshConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    if [ -L "$HOME/.ssh/config" ]; then
      tmp="$HOME/.ssh/config.hermes-tmp"
      install -m 600 "$(readlink -f "$HOME/.ssh/config")" "$tmp"
      mv -f "$tmp" "$HOME/.ssh/config"
    fi

    if [ ! -e "$HOME/.ssh/config.local" ]; then
      install -m 600 /dev/null "$HOME/.ssh/config.local"
    else
      chmod 600 "$HOME/.ssh/config.local"
    fi
  '';

  # Keep the regular agent as a fallback until Bitwarden's SSH Agent is enabled.
  services.ssh-agent.enable = true;

  programs.bash.profileExtra = lib.mkOrder 1000 preferBitwardenAgent;
  # .zshenv читается и login-, и обычными шеллами — profileExtra не нужен.
  programs.zsh.envExtra = lib.mkOrder 1000 preferBitwardenAgent;
}
