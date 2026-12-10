{
  lib,
  systemName,
  sshLanInterface ? null,
  ...
}:
let
  # На laptop может быть включён Tailscale SSH: он перехватывает порт 22 на
  # tailscale0, и обычный OpenSSH через Tailscale доступен только на 2222.
  extraSshPorts = lib.optional (systemName == "laptop") 2222;
in
{
  services = {
    tailscale = {
      enable = true;
      openFirewall = true;
    };

    openssh = {
      enable = true;
      openFirewall = false;
      ports = [ 22 ] ++ extraSshPorts;
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "no";
      };
    };
  };

  # Провайдерский DPI обрывает долгое управляющее соединение Tailscale на
  # порту 80 ("map response long-poll timed out"): laptop висел в NoState и
  # не получал список устройств. Через HTTPS на 443 соединение не трогают.
  systemd.services.tailscaled.environment.TS_FORCE_NOISE_443 = "true";

  # SSH доступен только через Tailscale и доверенный LAN-интерфейс хоста.
  networking.firewall.interfaces = {
    tailscale0.allowedTCPPorts = [ 22 ] ++ extraSshPorts;
  }
  // lib.optionalAttrs (sshLanInterface != null) {
    "${sshLanInterface}".allowedTCPPorts = [ 22 ];
  };
}
