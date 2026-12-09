{
  lib,
  pkgs,
  systemName,
  ...
}:
let
  dshBootstrap = pkgs.writeShellApplication {
    name = "dsh-bootstrap";
    runtimeInputs = with pkgs; [
      coreutils
      git
      openssh
    ];
    text = builtins.readFile ./dsh-bootstrap.sh;
  };

  # dsh boot needs node-addon-require-builtin, which locates private Node state
  # by pattern-matching the binary. It only recognizes the official nodejs.org
  # builds; every nixpkgs nodejs fails with Unsupported/no-getter.
  nodeOfficial = pkgs.stdenv.mkDerivation rec {
    pname = "nodejs-official";
    version = "24.22.3";
    src = pkgs.fetchurl {
      url = "https://nodejs.org/dist/v${version}/node-v${version}-linux-x64.tar.xz";
      hash = "sha256-TysXWm1TpcYXqA26JnYjigaIzvKMbaTro1x9hE5m/Ps=";
    };
    nativeBuildInputs = [ pkgs.autoPatchelfHook ];
    buildInputs = [ pkgs.stdenv.cc.cc.lib ];
    dontConfigure = true;
    dontBuild = true;
    dontStrip = true;
    installPhase = ''
      mkdir -p $out
      cp -a bin include lib share $out/
    '';
  };

  dshSetup = pkgs.writeShellApplication {
    name = "dsh-setup";
    runtimeInputs = [
      nodeOfficial
      pkgs.pnpm
      pkgs.git
    ];
    text = ''
      ${dshBootstrap}/bin/dsh-bootstrap
      checkout="$HOME/PROJECTS/DSH"
      if [ ! -f "$checkout/apps/cli/src/bin.ts" ]; then
        printf 'dsh-setup: private checkout unavailable at %s; verify GitHub SSH access\n' "$checkout" >&2
        exit 1
      fi
      cd "$checkout"
      pnpm install --frozen-lockfile
    '';
  };

  dsh = pkgs.writeShellScriptBin "dsh" ''
    checkout="$HOME/PROJECTS/DSH"
    ${lib.optionalString (systemName == "pc") ''
      checkout="$checkout/.worktrees/krimax-web"
    ''}
    entry="$checkout/apps/cli/src/bin.ts"
    loader="$checkout/node_modules/tsx/dist/esm/index.mjs"
    if [ ! -r "$entry" ] || [ ! -r "$loader" ]; then
      printf 'dsh: private checkout or dependencies missing in %s\n' "$checkout" >&2
      ${lib.optionalString (systemName != "pc") ''
        echo "Run dsh-setup to install the private fork and its dependencies." >&2
      ''}
      exit 1
    fi
    export PATH="${
      lib.makeBinPath [
        nodeOfficial
        pkgs.pnpm
      ]
    }:$PATH"
    export TSX_TSCONFIG_PATH="$checkout/tsconfig.json"
    exec ${nodeOfficial}/bin/node --import "$loader" "$entry" "$@"
  '';

  dshDesktop = pkgs.writeShellScriptBin "dsh-desktop" ''
    exec ${pkgs.google-chrome}/bin/google-chrome-stable --app=https://dsh.karldk.net/ "$@"
  '';
in
{
  home.packages = [
    dsh
    dshDesktop
  ]
  ++ lib.optional (systemName != "pc") dshSetup;

  systemd.user.services.dsh-bootstrap = {
    Unit.Description = "Clone the private DSH checkout if missing";
    Service = {
      Type = "oneshot";
      ExecStart = "${dshBootstrap}/bin/dsh-bootstrap";
      TimeoutStartSec = 110;
    };
    Install.WantedBy = [ "default.target" ];
  };

  xdg.desktopEntries.dsh = {
    name = "DeepSeek Harness";
    comment = "DeepSeek Harness Web UI";
    exec = "${dshDesktop}/bin/dsh-desktop";
    terminal = false;
    categories = [ "Development" ];
  };
}
