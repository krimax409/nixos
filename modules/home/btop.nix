{ host, pkgs, ... }:
let
  # host — профиль железа: "desktop" у desktop и pc, где стоит NVIDIA.
  nvidia = host == "desktop";
in
{
  programs.btop = {
    enable = true;
    # btop-cuda показывает загрузку NVIDIA-GPU прямо в btop.
    package = if nvidia then pkgs.btop-cuda else pkgs.btop;

    settings = {
      color_theme = "TTY";
      theme_background = false;
      update_ms = 500;
      rounded_corners = false;
    };
  };

  # nvtop видит все GPU сразу (на pc — RTX и AMD iGPU).
  home.packages = [ pkgs.nvtop ];
}
