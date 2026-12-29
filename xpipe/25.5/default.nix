{ stdenvNoCC
, lib
, fetchurl
, makeDesktopItem
, autoPatchelfHook
, zlib
, fontconfig
, udev
, gtk3
, freetype
, alsa-lib
, makeShellWrapper
, libX11
, libXext
, libXdamage
, libXfixes
, libxcb
, libXcomposite
, libXcursor
, libXi
, libXrender
, libXtst
, libXxf86vm
, util-linux
, xdg-utils
, hicolor-icon-theme
, wrapGAppsHook3
, gsettings-desktop-schemas
, undmg
, darwin
}:

let
  inherit (stdenvNoCC.hostPlatform) system;
  throwSystem = throw "Unsupported system: ${system}";

  suffix = {
    x86_64-linux = "linux-x86_64.tar.gz";
    aarch64-linux = "linux-arm64.tar.gz";
    x86_64-darwin = "macos-x86_64.dmg";
    aarch64-darwin = "macos-arm64.dmg";
  }.${system} or throwSystem;

  hash = {
    x86_64-linux = "sha256-X5AOpCBn8MBnPRu5/srVdIUqKGl4OOjTrKspNyu+ypo=";
    aarch64-linux = "sha256-C9MHvIR32b02FD8+OIv8MrqgAk7Pa1PAiFw/zTjHLfY=";
    x86_64-darwin = "sha256-+vDtpZEYQz73ULAHKSMc2Es/KbZcIxpC6E+r8gGgjjM=";
    aarch64-darwin = "sha256-bMHgypAsOsEkbJka16tbrhYna2h4GZqPSUHyKido8lQ=";
  }.${system} or throwSystem;

  displayname = "XPipe";

  extraPath = lib.makeBinPath [ util-linux xdg-utils ];

in stdenvNoCC.mkDerivation rec {
  pname = "xpipe";
  version = "25.5";

  src = fetchurl {
    url = "https://github.com/xpipe-io/${pname}/releases/download/${version}/xpipe-portable-${suffix}";
    inherit hash;
  };

  sourceRoot = lib.optionalString stdenvNoCC.hostPlatform.isDarwin "${displayname}.app";

  nativeBuildInputs = [
    makeShellWrapper
  ]
  ++ lib.optionals (!stdenvNoCC.hostPlatform.isDarwin) [
    autoPatchelfHook
    wrapGAppsHook3
  ]
  ++ lib.optionals stdenvNoCC.hostPlatform.isDarwin [
    undmg
    darwin.autoSignDarwinBinariesHook
  ];

  # The arguments are added to our own wrappers instead
  dontWrapGApps = true;

  dontConfigure = true;
  dontBuild = true;

  # Ignore libavformat dependencies as we don't need them
  autoPatchelfIgnoreMissingDeps = true;

  buildInputs = []
  ++ lib.optionals (!stdenvNoCC.hostPlatform.isDarwin) [
      fontconfig
      zlib
      udev
      freetype
      gtk3
      alsa-lib
      libX11
      libXext
      libXdamage
      libXfixes
      libxcb
      libXcomposite
      libXcursor
      libXi
      libXrender
      libXtst
      libXxf86vm
      util-linux
      xdg-utils
      hicolor-icon-theme
      gsettings-desktop-schemas
  ]
  ++ lib.optionals stdenvNoCC.hostPlatform.isDarwin [
  ];

  desktopItem = makeDesktopItem {
    categories = [ "Network" ];
    comment = "Your entire server infrastructure at your fingertips";
    desktopName = displayname;
    exec = "/opt/${pname}/bin/xpipe open %U";
    genericName = "Shell connection hub";
    icon = "/opt/${pname}/logo.png";
    name = displayname;
    mimeTypes = [
      "x-scheme-handler/xpipe"
      "x-scheme-handler/ssh"
      "x-scheme-handler/sftp"
      "x-scheme-handler/s3"
    ];
  };

  installPhase =
    if !stdenvNoCC.hostPlatform.isDarwin then
    ''
    runHook preInstall

    pkg="${pname}"
    mkdir -p $out/opt/$pkg
    cp -r ./ $out/opt/$pkg

    mkdir -p "$out/bin"
    ln -s "$out/opt/$pkg/bin/xpipe" "$out/bin/$pkg"

    mkdir -p "$out/share/applications"
    cp -r "${desktopItem}/share/applications/" "$out/share/"

    substituteInPlace "$out/share/applications/${displayname}.desktop" --replace-fail "Exec=" "Exec=$out"
    substituteInPlace "$out/share/applications/${displayname}.desktop" --replace-fail "Icon=" "Icon=$out"

    mv "$out/opt/$pkg/bin/xpiped" "$out/opt/$pkg/bin/xpiped_raw"
    mv "$out/opt/$pkg/lib/app/xpiped.cfg" "$out/opt/$pkg/lib/app/xpiped_raw.cfg"
    mv "$out/opt/$pkg/scripts/xpiped_debug.sh" "$out/opt/$pkg/scripts/xpiped_debug_raw.sh"

    runHook postInstall
  ''
  else
  ''
    runHook preInstall

    mkdir -p "$out/Applications/${displayname}.app"
    cp -R . "$out/Applications/${displayname}.app"
    mkdir -p "$out/bin"
    ln -s "$out/Applications/${displayname}.app/Contents/MacOS/xpipe" "$out/bin/${pname}"

    runHook postInstall
  '';

  # gappsWrapperArgs is only populated in the fixup phase
  postFixup = lib.optionalString (!stdenvNoCC.hostPlatform.isDarwin) ''
    pkg="${pname}"
    makeShellWrapper "$out/opt/$pkg/bin/xpiped_raw" "$out/opt/$pkg/bin/xpiped" \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath [ fontconfig gtk3 udev ]}" \
      --prefix PATH : "${extraPath}" \
      --set XPIPE_EXTRA_PATH "${extraPath}" \
      "''${gappsWrapperArgs[@]}"
    makeShellWrapper "$out/opt/$pkg/scripts/xpiped_debug_raw.sh" "$out/opt/$pkg/scripts/xpiped_debug.sh" \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath [ fontconfig gtk3 udev ]}" \
      --prefix PATH : "${extraPath}" \
      --set XPIPE_EXTRA_PATH "${extraPath}" \
      "''${gappsWrapperArgs[@]}"
  '';

  meta = with lib; {
    description = "Your entire server infrastructure at your fingertips";
    homepage = "https://github.com/xpipe-io/${pname}";
    downloadPage = "https://github.com/xpipe-io/${pname}/releases/latest";
    sourceProvenance = with sourceTypes; [ binaryNativeCode ];
    changelog = "https://github.com/xpipe-io/${pname}/releases/tag/${version}";
    license = [ licenses.asl20 licenses.unfree ];
    maintainers = with maintainers; [ crschnick ];
    platforms = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
    mainProgram = pname;
  };
}
