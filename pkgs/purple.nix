{
  lib,
  stdenvNoCC,
  fetchurl,
}:

# Статический musl-бинарник из релизов апстрима. Их flake собирает Rust через
# crane + rust-overlay (отдельный toolchain, eval-warnings).
# Обновление: поменять version и hash (`nix store prefetch-file <url>`).
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "purple";
  version = "3.35.0";

  src = fetchurl {
    url = "https://github.com/erickochen/purple/releases/download/v${finalAttrs.version}/purple-${finalAttrs.version}-x86_64-unknown-linux-musl.tar.gz";
    hash = "sha256-Ftvkdmd9OnzLemuBFK2ZjNckrpJ7J8Bbz3EJsBOvuwQ=";
  };

  sourceRoot = ".";
  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 purple $out/bin/purple
    runHook postInstall
  '';

  meta = {
    description = "Terminal SSH client and config manager";
    homepage = "https://github.com/erickochen/purple";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "purple";
  };
})
