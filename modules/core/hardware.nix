{ pkgs, ... }:
{
  hardware = {
    graphics = {
      enable = true;
      # VDPAU поверх VA-API для старых плееров; VA-API даёт mesa (AMD/Intel)
      # или nvidia-vaapi-driver (modules/core/nvidia.nix).
      extraPackages = [ pkgs.libvdpau-va-gl ];
    };
    enableRedistributableFirmware = true;

    # DDC/CI monitor control (brightness sliders in win11-start-menu)
    i2c.enable = true;
  };

  environment.systemPackages = with pkgs; [ ddcutil ];
}
