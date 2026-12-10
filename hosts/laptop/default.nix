{ pkgs, config, ... }:
{
  imports = [
    ./hardware-configuration.nix
    ./wwan.nix
    ./../../modules/core
    ./../../modules/core/bootloader.nix
    ./../../modules/core/virtualization.nix
  ];

  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 20;
  };
  boot.loader.timeout = 5;

  environment.systemPackages = with pkgs; [
    acpi
    brightnessctl
    cpupower-gui
    powertop
  ];

  networking.networkmanager.dns = "systemd-resolved";
  services.resolved.enable = true;
  services.tailscale.useRoutingFeatures = "client";

  # Password hashes live in secrets/passwords.yaml (sops+age, encrypted in the
  # public repo). PIN-style password is only safe as long as the hash never
  # leaks into git — do NOT put hashedPassword inline again.
  sops.secrets.passwords-k = {
    sopsFile = ../../secrets/passwords.yaml;
    key = "k";
    neededForUsers = true;
  };
  sops.secrets.passwords-root = {
    sopsFile = ../../secrets/passwords.yaml;
    key = "root";
    neededForUsers = true;
  };
  users.users.k.hashedPasswordFile = config.sops.secrets.passwords-k.path;

  # Emergency login path: root with the same password as k, for TTY/rescue.
  users.users.root.hashedPasswordFile = config.sops.secrets.passwords-root.path;

  # Пароли применяются из конфига при каждой активации, иначе hashedPassword
  # срабатывает только на создании юзера (mutableUsers по умолчанию true).
  users.mutableUsers = false;

  users.users.k.extraGroups = [ "input" ];

  # Локальный метапоиск для Kimi Code (mcp-searxng → SEARXNG_URL).
  # Loopback-only: ключа нет в сторе — уходит в settings.yml через env-файл.
  sops.secrets.searxng-secret-key = {
    key = "SEARXNG_SECRET_KEY";
    owner = "searx";
    group = "searx";
    mode = "0400";
  };
  sops.templates."searxng.env" = {
    owner = "searx";
    group = "searx";
    mode = "0400";
    content = ''
      SEARXNG_SECRET_KEY=${config.sops.placeholder.searxng-secret-key}
    '';
  };

  services.searx = {
    enable = true;
    environmentFile = config.sops.templates."searxng.env".path;
    settings = {
      server = {
        bind_address = "127.0.0.1";
        port = 8888;
        secret_key = "$SEARXNG_SECRET_KEY";
        limiter = false;
        image_proxy = true;
      };
      # json обязателен: без него mcp-searxng получает 403.
      search.formats = [
        "html"
        "json"
      ];
      ui.infinite_scroll = false;
    };
  };

  services = {
    printing.enable = true;
    upower = {
      enable = true;
      percentageLow = 20;
      percentageCritical = 5;
      percentageAction = 3;
      criticalPowerAction = "PowerOff";
    };

    tlp = {
      enable = true;
      settings = {
        TLP_DISABLE_DEFAULTS = 1;
        CPU_SCALING_GOVERNOR_ON_AC = "performance";
        CPU_SCALING_GOVERNOR_ON_BAT = "powersave";
        CPU_ENERGY_PERF_POLICY_ON_AC = "performance";
        CPU_ENERGY_PERF_POLICY_ON_BAT = "balance_power";
        CPU_BOOST_ON_AC = 1;
        CPU_BOOST_ON_BAT = 1;
      };
    };
  };

  boot = {
    kernelModules = [ "acpi_call" ];
    extraModulePackages = with config.boot.kernelPackages; [
      acpi_call
      cpupower
    ];
  };

  # ThinkPad X13 Gen 2a + Intel 660p (SSDPEKNW010T8): after a warm reboot the
  # firmware still enumerates the SSD but cannot read it if APST left the drive
  # in its deepest power state (PS4), so it drops into the F12 boot menu; only a
  # cold boot worked. Keep APST during normal use (battery), but on shutdown and
  # reboot disable it and wake the drive to PS0 before the kernel resets.
  systemd.services.nvme-wake-before-reboot = {
    description = "Wake the NVMe SSD before reboot so the firmware can boot from it";
    wantedBy = [ "multi-user.target" ];
    before = [ "shutdown.target" ];
    conflicts = [ "shutdown.target" ];
    unitConfig.DefaultDependencies = false;
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.coreutils}/bin/true";
      ExecStop = pkgs.writeShellScript "nvme-wake-before-reboot" ''
        for ctrl in /sys/class/nvme/nvme*; do
          [ -e "$ctrl" ] || continue
          echo 0 > "$ctrl/power/pm_qos_latency_tolerance_us" || true
          ${pkgs.nvme-cli}/bin/nvme set-feature "/dev/''${ctrl##*/}" -f 0x02 -v 0 || true
        done
      '';
    };
  };
}
