{ lib, pkgs, ... }:
let
  scriptDir = ./scripts;
  # Зависимости, которых может не быть в PATH сессии. Скрипт видит их первыми.
  runtimeInputs = with pkgs; {
    record = [
      wf-recorder
      gifsicle
      slurp
      ffmpeg
      zenity
      wl-clipboard
      libnotify
      procps
    ];
    monitor-brightness = [
      ddcutil
      jq
    ];
    music = [ audacious ];
    lofi = [
      mpv
      procps
    ];
    vm-start = [
      libvirt
      virt-viewer
    ];
  };
  scripts = lib.pipe (builtins.readDir scriptDir) [
    (lib.filterAttrs (
      name: type: type == "regular" && lib.hasSuffix ".sh" name && name != "codex-update.sh"
    ))
    builtins.attrNames
    (map (
      file:
      let
        name = lib.removeSuffix ".sh" file;
      in
      pkgs.writeShellScriptBin name ''
        export PATH="${lib.makeBinPath (runtimeInputs.${name} or [ ])}:$PATH"
        ${builtins.readFile (scriptDir + "/${file}")}
      ''
    ))
  ];
in
{
  home.packages = scripts;
}
