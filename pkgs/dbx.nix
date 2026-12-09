{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  wrapGAppsHook3,
  webkitgtk_4_1,
  gtk3,
  glib,
  glib-networking,
  libsoup_3,
  cairo,
  gdk-pixbuf,
  dbus,
  fontconfig,
  wayland,
  libayatana-appindicator,
  gst_all_1,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "dbx";
  version = "0.6.78";

  src = fetchurl {
    url = "https://github.com/t8y2/dbx/releases/download/v${finalAttrs.version}/DBX_${finalAttrs.version}_amd64.deb";
    hash = "sha256-9u0DbQLHQm9Vk6e0hNtJhxphSfHy3qAElea4d4gDerY=";
  };

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    wrapGAppsHook3
  ];

  buildInputs = [
    webkitgtk_4_1
    gtk3
    glib
    glib-networking
    libsoup_3
    cairo
    gdk-pixbuf
    dbus
    fontconfig
    wayland
    stdenv.cc.cc.lib
    # WebKitGTK media pipeline (silences "GStreamer element appsink not found").
    gst_all_1.gst-plugins-base
  ];

  # Tray icon library is dlopen()ed at runtime (not in DT_NEEDED).
  runtimeDependencies = [ libayatana-appindicator ];

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb -x $src .
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall

    install -Dm755 usr/bin/dbx $out/bin/dbx
    install -Dm644 usr/share/applications/DBX.desktop $out/share/applications/dbx.desktop
    for size in 32x32 128x128; do
      install -Dm644 usr/share/icons/hicolor/$size/apps/dbx.png \
        $out/share/icons/hicolor/$size/apps/dbx.png
    done
    install -Dm644 "usr/share/icons/hicolor/256x256@2/apps/dbx.png" \
      $out/share/icons/hicolor/256x256/apps/dbx.png

    runHook postInstall
  '';

  meta = {
    description = "Open-source database management tool (Tauri 2), prebuilt upstream release";
    homepage = "https://github.com/t8y2/dbx";
    license = lib.licenses.asl20;
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "dbx";
  };
})
