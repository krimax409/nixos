{ lib, pkgs, ... }:
{
  hardware.nvidia = {
    modesetting.enable = true;
    # Открытые модули ядра поддерживаются начиная с Turing (RTX 20xx). Хост с
    # подходящей картой включает их сам (см. hosts/pc).
    open = lib.mkDefault false;
    # Сохранять VRAM при suspend/hibernate: без этого после сна на Wayland
    # бывают артефакты и падения приложений.
    powerManagement.enable = true;
  };

  # VA-API поверх NVDEC: аппаратное декодирование видео в браузерах и mpv.
  hardware.graphics.extraPackages = [ pkgs.nvidia-vaapi-driver ];

  # DDC/CI over HDMI fails with the proprietary driver's hardware I2C
  # controller (known NVIDIA bug; ddcutil docs: "Special Nvidia Driver
  # Settings"). Software I2C fixes it: monitor-brightness (win11-start-menu
  # brightness sliders) works over both DP and HDMI after this.
  boot.extraModprobeConfig = ''
    options nvidia NVreg_RegistryDwords=RMUseSwI2c=0x01;RMI2cSpeed=100
  '';

  services.xserver.videoDrivers = [ "nvidia" ];
}
