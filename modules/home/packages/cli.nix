{ pkgs, ... }:
let
  cliproxyapi = pkgs.callPackage ../../../pkgs/cliproxyapi.nix { };

  # Upstream CLIs are distributed through npm rather than nixpkgs. Keep the
  # versions explicit while letting their own package managers resolve the
  # JavaScript dependency trees on first use.
  omp = pkgs.writeShellScriptBin "omp" ''
    exec ${pkgs.bun}/bin/bunx --bun @oh-my-pi/pi-coding-agent@18.1.20 "$@"
  '';
  kimi = pkgs.writeShellScriptBin "kimi" ''
    exec ${pkgs.nodejs}/bin/npx --yes @moonshot-ai/kimi-code@2.7.3 "$@"
  '';
in
{
  home.packages = with pkgs; [
    ## Better core utils
    duf # disk information
    eza # ls replacement
    fd # find replacement
    gping # ping with a graph
    gtrash # rm replacement, put deleted files in system trash
    hexyl # hex viewer
    man-pages # extra man pages
    ncdu # disk space
    ripgrep # grep replacement
    sops # encrypted secrets
    bitwarden-cli # bw — fetch sops age key from Bitwarden on new machines

    ## Tools / useful cli
    asciinema
    asciinema-agg
    binsider
    bitwise # cli tool for bit / hex manipulation
    broot # tree files view
    caligula # User-friendly, lightweight TUI for disk imaging
    cliproxyapi
    omp # Oh My Pi coding agent
    kimi # Kimi Code CLI
    opencode # OpenCode coding agent CLI
    hyperfine # benchmarking tool
    llmfit # match LLM models to available hardware
    pastel # cli to manipulate colors
    swappy # snapshot editing tool
    tdf # cli pdf viewer
    tmux # terminal multiplexer (fractal тянет свой через обёртку)
    tokei # project line counter
    woomer # screen zoom for wayland (SUPER + =)
    yt-dlp-light

    ## TUI
    (pkgs.callPackage ../../../pkgs/purple.nix { }) # TUI SSH manager
    toipe # typing test in the terminal
    tomato-c # TUI pomodoro timer
    ttyper # cli typing test

    ## Monitoring / fetch
    htop
    nitch # system fetch util
    onefetch # fetch utility for git repo
    wavemon # monitoring for wireless network devices

    ## Fun / screensaver
    asciiquarium-transparent
    cmatrix
    countryfetch
    lavat
    pipes # command: pipes.sh
    sl
    tty-clock

    ## Multimedia
    ani-cli
    imv
    lowfi
    mpv
    mpvpaper

    ## Utilities
    entr # perform action when file change
    ffmpeg
    file # Show file information
    jq # JSON processor
    killall
    libnotify
    mimeo
    openssl
    pamixer # pulseaudio command line mixer
    playerctl # controller for media players
    unzip
    wl-clipboard # clipboard utils for wayland (wl-copy, wl-paste)
    xdg-utils

    winetricks
    wineWow64Packages.waylandFull
  ];
}
