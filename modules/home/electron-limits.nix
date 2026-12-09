{ config, lib, ... }:
# Лимиты памяти для приложений через drop-in'ы systemd scope.
#
# Chromium/Electron сами переносят себя в scope `app-<desktop-id>-<PID>.scope`.
# Drop-in с префиксом `app-<desktop-id>-.scope.d` применяется ко всем таким
# scope. Дефис внутри desktop-id systemd экранирует как `\x2d`: Discord Canary
# живёт в `app-discord\x2dcanary-<PID>.scope`, поэтому каталог называется так же.
# Проверка: `systemctl --user show 'app-discord\x2dcanary-*.scope' -p DropInPaths`.
#
# MemoryHigh — мягкий лимит: ядро агрессивно реклеймит, процесс тормозит, но живёт.
# MemoryMax  — жёсткий лимит: OOM внутри cgroup убивает самый тяжёлый процесс
#              (обычно рендерер), Discord перезагружает окно.
{
  xdg.configFile = {
    # Discord Canary: main (~300 MiB) + renderer (1–2 GiB норма, до 15 GiB при утечке).
    "systemd/user/app-discord\\x2dcanary-.scope.d/limits.conf".text = ''
      [Scope]
      MemoryHigh=6G
      MemoryMax=8G
    '';

    # Chrome: все вкладки в одном scope.
    "systemd/user/app-com.google.Chrome-.scope.d/limits.conf".text = ''
      [Scope]
      MemoryHigh=4G
      MemoryMax=6G
    '';
  };

  # Drop-in'ы не являются unit-файлами, sd-switch их не отслеживает.
  home.activation.reloadSystemdUser = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${config.systemd.user.systemctlPath} --user daemon-reload
  '';
}
