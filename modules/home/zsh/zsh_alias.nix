{ systemName, ... }:
let
  # Прокси Throne для CLI-агентов. В обход, помимо loopback, идёт
  # 100.64.0.0/10 — CGNAT-диапазон Tailscale: peers тайлнета доступны только
  # напрямую через tailscale0, а прокси на них отвечает 502. Без этого
  # запущенный из терминала `hermes desktop` не получал WebSocket-тикет
  # у gateway на hermes-vm и висел на экране загрузки.
  noProxy = "localhost,127.0.0.1,::1,100.64.0.0/10,.ts.net";
  proxyUrl = "http://127.0.0.1:2080";
  proxyEnv = "NO_PROXY=${noProxy} no_proxy=${noProxy} HTTPS_PROXY=${proxyUrl} HTTP_PROXY=${proxyUrl} ALL_PROXY=${proxyUrl}";
in
{
  programs.zsh = {
    shellAliases = {
      # Utils
      c = "clear";
      cd = "z";
      tt = "gtrash put";
      cat = "bat";
      nano = "micro";
      claude = "${proxyEnv} command claude";
      codex = "${proxyEnv} command codex";
      agent = "${proxyEnv} command agent";
      diff = "delta --diff-so-fancy --side-by-side";
      pipes = "pipes.sh";
      less = "bat";
      f = "superfile";
      py = "python";
      ipy = "ipython";
      icat = "kitten icat";
      dsize = "du -hs";
      pdf = "tdf";
      open = "xdg-open";
      space = "ncdu";
      man = "BAT_THEME='default' batman";

      l = "eza --icons  -a --group-directories-first -1"; # EZA_ICON_SPACING=2
      ll = "eza --icons  -a --group-directories-first -1 --no-user --long";
      tree = "eza --icons --tree --group-directories-first";

      # Nixos
      cdnix = "cd /etc/nixos/nixos-config && zeditor /etc/nixos/nixos-config";
      ns = "nom-shell --run zsh";
      nd = "nom develop --command zsh";
      nb = "nom build";
      nc = "nh clean all --keep 5";
      # nh wraps internal sudo calls in `env`, incompatible with NOPASSWD allowlist.
      # nixos-rebuild is in the allowlist → passwordless.
      # nfu uses nh intentionally: flake update is infrequent, tty password is fine.
      # systemName — атрибут flake (pc/desktop/laptop); host — профиль железа,
      # на pc он равен "desktop", поэтому для сборки не годится.
      nft = "sudo nixos-rebuild test --flake /etc/nixos/nixos-config#${systemName}";
      nfs = "sudo nixos-rebuild switch --flake /etc/nixos/nixos-config#${systemName}";
      # Применить при следующей перезагрузке (обновление ядра/драйвера NVIDIA).
      nfb = "sudo nixos-rebuild boot --flake /etc/nixos/nixos-config#${systemName}";
      nfu = "nh os switch --update";

      # python
      piv = "python -m venv .venv";
      psv = "source .venv/bin/activate";

    };
  };
}
