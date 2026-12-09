# KeePassXC as the freedesktop Secret Service provider.
# Replaces gnome-keyring (see modules/core/services.nix — disabled there).
# The database is unlocked by a keyfile (~/.config/keepassxc/keyfile) and has
# NO password: the unlock dialog cannot be satisfied by typing one. If the
# keyfile is lost, the DB is unrecoverable — it lives next to the DB on purpose;
# this host treats keyfile-as-secret as acceptable (same as an unlocked keyring).
#
# Lifecycle: systemd user service `keepassxc` (graphical-session.target) on all
# hosts and compositors. It is "active" only once a collection is unlocked, so
# clients ordered After= it (Bitwarden, Orca) never see a locked store.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  configDir = "${config.xdg.configHome}/keepassxc";
  dbPath = "${configDir}/Passwords.kdbx";
  keyfilePath = "${configDir}/keyfile";

  # Creates the keyfile and an empty DB whose root group is exposed over
  # org.freedesktop.secrets. No-op once both exist.
  keepassxcInit = pkgs.writeShellScript "keepassxc-init" ''
    set -euo pipefail
    mkdir -p ${lib.escapeShellArg configDir}
    if [ ! -f ${lib.escapeShellArg keyfilePath} ]; then
      ${pkgs.openssl}/bin/openssl rand -base64 32 > ${lib.escapeShellArg keyfilePath}
      chmod 600 ${lib.escapeShellArg keyfilePath}
    fi
    if [ ! -f ${lib.escapeShellArg dbPath} ]; then
      tmp=$(mktemp -d)
      ${pkgs.keepassxc}/bin/keepassxc-cli db-create \
        --set-key-file ${lib.escapeShellArg keyfilePath} \
        "$tmp/base.kdbx" < /dev/null
      ${pkgs.keepassxc}/bin/keepassxc-cli export \
        --no-password -k ${lib.escapeShellArg keyfilePath} -f xml \
        "$tmp/base.kdbx" > "$tmp/base.xml"
      # Expose the root group as the Secret Service collection — the setting
      # is stored in DB custom data (FDO_SECRETS_EXPOSED_GROUP), writable
      # only via the XML export/import round-trip.
      ${pkgs.python3}/bin/python3 - "$tmp/base.xml" <<'PYEOF'
    import re, base64, uuid, sys
    x = open(sys.argv[1]).read()
    m = re.search(r"<Group>\s*<UUID>([^<]+)</UUID>", x)
    u = str(uuid.UUID(bytes=base64.b64decode(m.group(1))))
    item = (
        "<Item><Key>FDO_SECRETS_EXPOSED_GROUP</Key>"
        f"<Value>{{{u}}}</Value>"
        "<LastModificationTime>2026-09-26T14:00:00Z</LastModificationTime>"
        "</Item>"
    )
    x = x.replace("</CustomData>", item + "\n\t\t</CustomData>", 1)
    open(sys.argv[1], "w").write(x)
    PYEOF
      ${pkgs.keepassxc}/bin/keepassxc-cli import \
        --set-key-file ${lib.escapeShellArg keyfilePath} \
        "$tmp/base.xml" ${lib.escapeShellArg dbPath} < /dev/null
      rm -rf "$tmp"
    fi
  '';

  # KeePassXC crashes deterministically (SIGSEGV in MainWindow::bringToFront)
  # when it auto-unlocks a DB passed on the command line while started
  # detached — upstream https://github.com/keepassxreboot/keepassxc/issues/13521.
  # So it starts with no DB and the DB is opened over its own D-Bus API.
  # A locked DB is still published as a collection, hence the Locked check.
  keepassxcUnlock = pkgs.writeShellScript "keepassxc-unlock" ''
    set -u
    PATH=${
      lib.makeBinPath [
        pkgs.systemd
        pkgs.jq
        pkgs.coreutils
      ]
    }
    unlocked() {
      local collection
      for collection in $(busctl --user --json=short get-property org.freedesktop.secrets \
          /org/freedesktop/secrets org.freedesktop.Secret.Service Collections 2>/dev/null |
          jq -r '.data[]'); do
        [ "$(busctl --user --json=short get-property org.freedesktop.secrets "$collection" \
            org.freedesktop.Secret.Collection Locked 2>/dev/null | jq -r .data)" = false ] && return 0
      done
      return 1
    }
    for _ in $(seq 45); do
      unlocked && exit 0
      busctl --user call org.keepassxc.KeePassXC.MainWindow /keepassxc \
        org.keepassxc.KeePassXC.MainWindow openDatabase sss \
        ${lib.escapeShellArg dbPath} "" ${lib.escapeShellArg keyfilePath} >/dev/null 2>&1 || true
      sleep 1
    done
    echo "keepassxc-unlock: collection is still locked" >&2
    exit 1
  '';
in
{
  home.packages = [ pkgs.keepassxc ];

  # Read-only symlink into the store on purpose: settings are declarative.
  # KeePassXC keeps window/recent-files state in ~/.cache/keepassxc/keepassxc.ini.
  xdg.configFile."keepassxc/keepassxc.ini" = {
    text = lib.generators.toINI { } {
      GUI = {
        # Tray host is noctalia (Hyprland and niri): start hidden in the tray,
        # and closing the window must not take the Secret Service down.
        MinimizeOnStartup = true;
        ShowTrayIcon = true;
        MinimizeToTray = true;
        MinimizeOnClose = true;
      };
      General = {
        DropToBackgroundOnCopy = false;
        # Reopening the last DB at startup shows a locked DB and its unlock
        # dialog (keyfile-only DB, so no password ever works). The service
        # opens it over D-Bus instead.
        OpenPreviousDatabasesOnStartup = false;
      };
      # This instance is a headless Secret Service provider: auto-locking the
      # DB would deadlock every client the same way gnome-keyring did.
      Security = {
        LockDatabaseIdle = false;
        LockDatabaseMinimize = false;
        LockDatabaseScreenLock = false;
        LockDatabaseOnUserSwitch = false;
      };
      FdoSecrets = {
        Enabled = true;
        ShowNotification = false;
        ConfirmDeleteItem = false;
        ConfirmAccessItem = false;
        UnlockBeforeSearch = false;
      };
      Browser = {
        Enabled = false;
      };
      SSHAgent = {
        Enabled = false;
      };
      PasswordGenerator = {
        AdditionalChars = "";
        ExcludedChars = "";
      };
    };
    force = true;
  };

  systemd.user.services.keepassxc = {
    Unit = {
      Description = "KeePassXC (freedesktop Secret Service)";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      # Started once the main-window D-Bus API is up; "active" only after the
      # DB is unlocked (ExecStartPost).
      Type = "dbus";
      BusName = "org.keepassxc.KeePassXC.MainWindow";
      ExecStartPre = "${keepassxcInit}";
      ExecStart = "${pkgs.keepassxc}/bin/keepassxc --minimized";
      ExecStartPost = "${keepassxcUnlock}";
      TimeoutStartSec = 90;
      Restart = "always";
      RestartSec = 3;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  # No D-Bus activation file for org.freedesktop.secrets on purpose: KeePassXC
  # claims the name before its DB is unlocked, so an activated early request
  # hits a locked collection and pops the "Unlock Database" dialog. Clients
  # are ordered after keepassxc.service instead (Bitwarden below, Orca in
  # packages/gui.nix, noctalia in the compositor configs).

  # Bitwarden autostarts via its own ~/.config/autostart entry, which
  # xdg-autostart-generator turns into this unit. A drop-in (not a full unit)
  # keeps the generated unit and only adds ordering.
  xdg.configFile."systemd/user/app-bitwarden@autostart.service.d/10-after-keepassxc.conf".text = ''
    [Unit]
    Wants=keepassxc.service
    After=keepassxc.service
  '';
}
