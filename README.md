# KDK NixOS Config

Личная конфигурация NixOS для трёх машин. Основа — Nix Flakes, Home Manager,
Hyprland/Niri и Noctalia.

| Хост      | Железо                                   | Сеанс по умолчанию        | stateVersion (system / home) |
|-----------|------------------------------------------|---------------------------|------------------------------|
| `pc`      | Ryzen 9 7950X, RTX 4070 Ti SUPER + iGPU  | Hyprland (Niri — fallback) | 26.05 / 24.05                |
| `desktop` | NVIDIA                                   | Niri                      | 24.05 / 24.05                |
| `laptop`  | AMDGPU/Mesa                              | Hyprland (Niri — fallback) | 25.11 / 25.11                |

Конфигурация намеренно простая: обычные NixOS/Home Manager модули, явные
импорты и никаких собственных фабрик или скрытых зависимостей.

## Структура

```text
.
├── flake.nix                 # Входная точка и hostSettings для трёх хостов
├── configs/
│   ├── hyprland/             # hyprland.lua и профиль Noctalia для Hyprland
│   ├── niri/                 # Общая и host-specific конфигурация Niri
│   ├── noctalia/             # База, палитры и GUI overrides Noctalia
│   ├── quickshell/           # Меню «Пуск» (Super+D)
│   └── proxy/                # Общий PAC для Chromium-браузеров
├── hosts/
│   ├── pc/                   # Железо, GPU, envoy-origin для dsh.karldk.net
│   ├── desktop/              # Desktop hardware, limine + Secure Boot
│   └── laptop/               # Laptop hardware, TLP, WWAN, SearXNG
├── modules/
│   ├── core/                 # Системные NixOS-модули
│   └── home/                 # Home Manager и приложения
│       ├── packages/         # CLI, GUI и dev-пакеты
│       ├── scripts/          # Пользовательские скрипты
│       └── zsh/              # Zsh, aliases и keybindings
├── pkgs/                     # Собственные derivation'ы
├── secrets/                  # sops + age (зашифровано)
└── tests/                    # Проверки скриптов и лаунчера
```

### specialArgs

`flake.nix` передаёт в NixOS и Home Manager модули:

- `systemName` — атрибут flake (`pc`, `desktop`, `laptop`). Используйте его,
  когда нужно отличить конкретную машину или собрать её конфигурацию.
- `host` — профиль железа. У `pc` он равен `"desktop"`, поэтому общие для
  NVIDIA-машин настройки пишутся через `host == "desktop"`.
- `hyprlandEnabled`, `hostname`, `username`, `configRoot`, `sshLanInterface`.

Список общих системных модулей находится в `modules/core/default.nix`, список
пользовательских модулей — в `modules/home/default.nix`. Загрузчик, NVIDIA и
виртуализация подключаются в конфигурации каждого хоста.

## Команды

```bash
# Проверить flake
nix flake check --no-build

# Собрать конфигурацию без активации
nixos-rebuild build --flake .#pc

# Применить конфигурацию текущего хоста (без пароля, см. «sudo»)
nft                # sudo nixos-rebuild test   --flake /etc/nixos/nixos-config#<systemName>
nfs                # sudo nixos-rebuild switch --flake /etc/nixos/nixos-config#<systemName>
nfb                # sudo nixos-rebuild boot   --flake …  — применится после перезагрузки

# Обновить inputs и сразу применить (запросит пароль)
nfu                # nh os switch --update

# Форматировать Nix и shell-файлы
treefmt
```

## Добавление программы

Для простого пакета добавьте его в один из файлов `modules/home/packages/`.
Для программы с настройками создайте обычный Home Manager модуль:

```nix
{ pkgs, ... }:
{
  home.packages = [ pkgs.example ];
}
```

Затем явно добавьте файл в `imports` внутри `modules/home/default.nix`.

## Hyprland

`laptop` и `pc` по умолчанию входят в Hyprland с прокручиваемыми колонками и
Noctalia. Раскладка, правила окон и сочетания — в `configs/hyprland/hyprland.lua`,
профиль панели — в `configs/hyprland/noctalia/config.toml`. Настройки и
состояние Noctalia в Hyprland отделены от Niri. `desktop` использует Niri.
В `tuigreet` (`F3`) есть **Hyprland** и **Niri (fallback)**.

## Видеокарта на pc

Монитор обычно подключён к HDMI материнской платы: Hyprland работает на AMD iGPU
(`AQ_DRM_DEVICES`), а RTX 4070 Ti SUPER остаётся для CUDA и игр. Логика выбора
карты и режима монитора — в `~/.config/uwsm/env-hyprland`, который генерирует
`hosts/pc/default.nix`. Если монитор подключить к RTX, Hyprland запустится на
ней с 155 Гц.

- Открытые модули ядра NVIDIA, VRAM сохраняется при suspend.
- Vulkan/DXVK (Steam, Proton) и CUDA сами выбирают RTX. Для OpenGL-приложений:
  `nvidia-offload <команда>`.
- `nvtop` и `btop` показывают загрузку обеих карт.

## Niri и Noctalia

Конфиги не копируются в Nix store: Home Manager создаёт out-of-store симлинки
на редактируемые файлы этого репозитория.

- `configs/niri/common.kdl` содержит общие binds, layout и window rules.
- `configs/niri/desktop.kdl` и `configs/niri/laptop.kdl` — точки входа хостов.

**Ловушка include'ов niri:** секции устройств в `input {}` (`touchpad`,
`mouse`, `trackpoint`, …) **не мержатся** между include'ами — более поздний
блок полностью заменяет предыдущий (например `touchpad` в `laptop.kdl`
затирает весь `touchpad` из `common.kdl`, включая `tap` и `natural-scroll`).
Поэтому все опции конкретного устройства держите в одном месте — в
host-конфиге. То же касается `output`, `layout`, `animations` и других
non-merging секций (см. niri wiki «Configuration: Include»).
- `configs/noctalia/config.toml` содержит общую базу Noctalia.
- `configs/noctalia/palettes/` содержит общие пользовательские палитры.
- `configs/noctalia/<host>/settings.toml` содержит изменения из GUI для хоста.
- `Super+D` открывает меню приложений Quickshell на активном мониторе.
  На главной полный каталог с группами по буквам начинается сразу под
  закреплёнными. Плитки и каталог прокручиваются вместе; поиск и нижние
  системные кнопки остаются на месте.
  `configs/quickshell/win11-start-menu/defaults.json` задаёт начальные закрепления,
  быстрые действия и питание. Порядок и история хранятся отдельно в
  `$XDG_STATE_HOME/win11-start-menu/state.json` (`~/.local/state` по умолчанию).

Поиск сразу получает фокус и учитывает перепутанную раскладку RU/EN. Стрелки
меняют выбранный результат, `Enter` запускает его, `Ctrl+L` выделяет запрос.
Без запроса `↓` ведёт к закреплённым и дальше к каталогу. `Esc` отменяет
перетаскивание, закрывает подменю, очищает запрос, возвращает из справки или
закрывает лаунчер — в зависимости от текущего состояния.

ПКМ или `Shift+F10` открывают контекстные действия. Чтобы переставить
закреплённое приложение, перетащите его или нажмите `Ctrl+←` / `Ctrl+→`
на сфокусированной плитке. Запасной лаунчер Noctalia — `Super+Shift+D`.
Визуальные правила описаны в [DESIGN.md](DESIGN.md). Тесты лаунчера:
`bash tests/win11-start-menu.bash`; для QtTest укажите путь к Qt 6
`qmltestrunner` в `QMLTESTRUNNER`, если он не в `PATH`.

Noctalia записывает изменения GUI через симлинк прямо в соответствующий
`settings.toml`. Общая тема и раскладка панели задаются в `config.toml`, а в
host overrides следует оставлять только различия оборудования и пользовательские
настройки конкретной машины. После изменения настроек в GUI обязательно проверьте
версионируемые файлы:

```bash
git diff -- configs/niri configs/noctalia
```

`state.toml`, история уведомлений, кэши, плагины и локальные секреты Noctalia
остаются в пользовательских XDG-каталогах и не версионируются.

## Прокси браузеров

Chrome и Brave имеют три launcher-профиля: обычный использует общий
`configs/proxy/throne.pac` с автоматическим fallback на прямое соединение.
Локальный user-сервис отдаёт PAC браузерам по `http://127.0.0.1:18765/throne.pac`,
`Proxy Only` всегда подключается через `127.0.0.1:2080`, а `Direct` полностью
обходит прокси. Права на TUN-режим Throne выдаёт `programs.throne.tunMode`;
правила внешних маршрутов задаются в самом Throne. Локальные адреса PAC всегда направляет напрямую.

## sudo и применение конфигурации

`modules/core/sudo.nix` разрешает пользователю беспарольный `sudo` для
`nixos-rebuild`, `systemctl` и `git`. Это осознанный компромисс: через любую из
этих команд процесс от имени пользователя может получить root (например,
`git -c core.pager=…` или пересборка из репозитория в `$HOME`). Всё остальное из
`wheel` требует пароль.

`nh` в этот список **не входит намеренно.** Он несовместим с allowlist по своему
устройству:

1. `nh os switch` отказывается работать под root («It will escalate its
   privileges internally as needed»), поэтому правило на сам бинарь `nh`
   недостижимо.
2. Эскалацию `nh` делает сам, и оборачивает её в `env`, чтобы протащить
   переменные окружения через границу привилегий:

   ```text
   COMMAND=/run/current-system/sw/bin/env PATH=... NH_FLAKE=... \
           /nix/store/<hash>/bin/switch-to-configuration test
   ```

   `sudo` видит здесь команду `env`, а не `switch-to-configuration`, поэтому
   правило вида `/nix/store/*/bin/switch-to-configuration` не сматчится никогда.
   А `NOPASSWD` на `env` — это беспарольный root на что угодно
   (`sudo env LD_PRELOAD=... любая_команда`), то есть строго хуже честного
   `security.sudo.wheelNeedsPassword = false`.

Поэтому `nfs` и `nft` вызывают `nixos-rebuild` напрямую — он есть в allowlist и
запускается как root без внутренней эскалации. `nh` остаётся для интерактивных
задач: `nfu` (обновление inputs) и `nc` (`nh clean`). Пароль там спрашивается
один раз на `timestamp_timeout=15` минут, что для нечастых операций нормально.

Флаг `nh --elevation-strategy passwordless` проблему не решает: он лишь
добавляет `sudo -n`, а команда под ним всё равно остаётся `env`.

## SSH

Доступ описан в `modules/core/tailscale.nix`. Аутентификация только по ключу:
`PasswordAuthentication` и `KbdInteractiveAuthentication` выключены, root-логин
запрещён.

Порт 22 **не открыт глобально.** `services.openssh.openFirewall = false`, а
доступ выдаётся через `networking.firewall.interfaces`: `tailscale0` на всех
машинах и host-specific LAN-интерфейс (`enp6s0` на pc, `enp8s0` на desktop,
`wlp3s0` на laptop). Laptop дополнительно слушает порт 2222 только на
`tailscale0`, чтобы обычный OpenSSH оставался доступен независимо от Tailscale
SSH на порту 22. Глобальное правило открыло бы SSH и на публичных
IPv6-адресах. На pc дополнительно разрешён root-логин по ключу с `desktop`
для `nixos-rebuild --target-host root@pc`.

Публичные ключи лежат в `keys/` и подключаются через
`users.users.<user>.openssh.authorizedKeys.keyFiles`. OpenSSH читает и
`%h/.ssh/authorized_keys`, и `/etc/ssh/authorized_keys.d/%u`, поэтому
декларативные ключи добавляются к существующим императивным, а не заменяют их.

## Секреты

`secrets/*.yaml` зашифрованы sops (age-ключ в `~/.config/sops/age/keys.txt`,
см. `modules/home/sops-bootstrap.nix`). Общие секреты лежат в
`secrets/common.yaml`, пароли laptop — в `secrets/passwords.yaml`.

Secret Service (`org.freedesktop.secrets`) даёт KeePassXC — user-сервис
`keepassxc`, база открывается keyfile'ом без пароля
(`modules/home/keepassxc.nix`).

## Особенности

- Niri и Noctalia работают нативно на Wayland; XWayland обеспечивает
  `xwayland-satellite`.
- NVIDIA есть на `pc` и `desktop`; laptop использует AMDGPU/Mesa.
- Steam, Gamescope, GameMode, QEMU/KVM и virt-manager включены на всех машинах.
- Приложения из меню «Пуск» запускаются в собственных systemd scope
  (`app-<id>-*.scope`), а не внутри `quickshell.service`.
- Некоторые приложения используют локальный прокси Throne `127.0.0.1:2080`.

Значения `system.stateVersion` и `home.stateVersion` (см. таблицу выше) не
обновляются вместе с nixpkgs.
