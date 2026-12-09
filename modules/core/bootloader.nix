{
  config,
  lib,
  pkgs,
  ...
}:
let
  efibootmgr = lib.getExe pkgs.efibootmgr;
in
{
  boot.loader.efi = {
    canTouchEfiVariables = true;
    efiSysMountPoint = "/boot";
  };

  # When bootctl updates systemd-boot it sometimes registers a new
  # "Linux Boot Manager" entry whose device path is HD(0,GPT,00000000-…): it
  # failed to resolve the ESP. ThinkPad firmware puts that entry first and, on
  # a warm reboot, stops at it and shows the boot menu instead of falling back
  # to the valid entry (a cold boot happens to skip it). Drop such entries after
  # every boot loader install; the valid entry then becomes first again.
  boot.loader.systemd-boot.extraInstallCommands = lib.mkIf config.boot.loader.efi.canTouchEfiVariables ''
    ${efibootmgr} -v \
      | ${lib.getExe pkgs.gnused} -n 's/^Boot\([0-9A-Fa-f]\{4\}\)\*\{0,1\} .*HD(0,GPT,00000000-0000-0000-0000-000000000000,.*/\1/p' \
      | while read -r entry; do
          echo "Removing broken EFI boot entry Boot$entry (zero partition GUID)"
          ${efibootmgr} -q -b "$entry" -B
        done
  '';

  boot.kernelPackages = pkgs.linuxPackages_zen;
  boot.supportedFilesystems = [ "ntfs" ];
}
