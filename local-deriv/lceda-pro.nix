{
  lib,
  stdenv,
  fetchurl,
  libarchive,
  autoPatchelfHook,
  makeWrapper,
  electron_44,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "lceda-pro";
  version = "4.1.140";

  src = fetchurl {
    url = "https://image.lceda.cn/files/lceda-pro-linux-x64-${finalAttrs.version}.zip";
    hash = "sha256-qODAOoQcHVPn6vljGGsl7Ub7FJF3f6CE0qjOfcVZVx8=";
    # image.lceda.cn throttles curl's default User-Agent to ~100 KB/s.
    curlOptsList = [
      "-A"
      "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
      "-e"
      "https://lceda.cn/"
    ];
  };

  sourceRoot = ".";

  nativeBuildInputs = [
    autoPatchelfHook
    libarchive
    makeWrapper
  ];

  # Bundled napi-v3 sqlite3 addon links libstdc++ / libgcc_s in addition to glibc.
  buildInputs = [
    stdenv.cc.cc.lib
  ];

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  # Upstream's zip has a mismatched local/central header on the Chinese EULA PDF,
  # making Info-ZIP unzip exit 1. Extract the needed runtime/assets with bsdtar
  # under C.UTF-8 so bsdtar can scan the archive's UTF-8 entry cleanly.
  unpackPhase = ''
    runHook preUnpack
    LC_ALL=C.UTF-8 bsdtar -xf "$src" \
      lceda-pro.xml \
      lceda-pro/LCEDA-Distribution-License.txt \
      lceda-pro/LICENSE \
      lceda-pro/docs \
      lceda-pro/icon \
      lceda-pro/lceda-pro.dkt \
      lceda-pro/locales \
      lceda-pro/resources
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall

    install -d "$out/bin" "$out/lib/${finalAttrs.pname}" \
      "$out/share/applications" "$out/share/mime/packages" \
      "$out/share/licenses/${finalAttrs.pname}"

    cp -r lceda-pro/resources "$out/lib/${finalAttrs.pname}/"
    if [ -d lceda-pro/locales ]; then
      cp -r lceda-pro/locales "$out/lib/${finalAttrs.pname}/"
    fi
    find "$out/lib/${finalAttrs.pname}" -type d -exec chmod 755 {} +
    find "$out/lib/${finalAttrs.pname}" -type f -exec chmod 644 {} +

    for licenseFile in \
      lceda-pro/LCEDA-Distribution-License.txt \
      lceda-pro/EasyEDA-Distribution-License.txt \
      lceda-pro/LICENSE; do
      if [ -f "$licenseFile" ]; then
        install -Dm644 "$licenseFile" \
          "$out/share/licenses/${finalAttrs.pname}/$(basename "$licenseFile")"
      fi
    done

    if [ -d lceda-pro/docs ]; then
      install -d "$out/share/doc/${finalAttrs.pname}"
      cp -r lceda-pro/docs/. "$out/share/doc/${finalAttrs.pname}/"
      find "$out/share/doc/${finalAttrs.pname}" -type d -exec chmod 755 {} +
      find "$out/share/doc/${finalAttrs.pname}" -type f -exec chmod 644 {} +
    fi

    for icon in lceda-pro/icon/icon_*x*.png; do
      if [ -f "$icon" ]; then
        base="$(basename "$icon")"
        size="''${base#icon_}"
        size="''${size%.png}"
        install -Dm644 "$icon" "$out/share/icons/hicolor/$size/apps/${finalAttrs.pname}.png"
        install -d "$out/share/icons/hicolor/$size/mimetypes"
        for mime in application-eprj application-eprj2 application-eprj3 application-epro application-epro2; do
          ln -s "../apps/${finalAttrs.pname}.png" \
            "$out/share/icons/hicolor/$size/mimetypes/$mime.png"
        done
      fi
    done

    if [ -f lceda-pro.xml ]; then
      install -Dm644 lceda-pro.xml "$out/share/mime/packages/${finalAttrs.pname}.xml"
    fi

    install -Dm644 lceda-pro/lceda-pro.dkt \
      "$out/share/applications/${finalAttrs.pname}.desktop"
    sed -E -i \
      -e "s|^Exec=.*|Exec=${finalAttrs.pname} %f|" \
      -e "s|^Icon=.*|Icon=${finalAttrs.pname}|" \
      -e "s|^Keywords=([^;].*[^;])$|Keywords=\1;|" \
      "$out/share/applications/${finalAttrs.pname}.desktop"

    # Unset ELECTRON_FORCE_IS_PACKAGED so Electron loads the unpacked resources/app
    # directory cleanly without redirecting process.resourcesPath into the runtime.
    makeWrapper ${lib.getExe electron_44} "$out/bin/${finalAttrs.pname}" \
      --unset ELECTRON_FORCE_IS_PACKAGED \
      --add-flags "$out/lib/${finalAttrs.pname}/resources/app" \
      --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true}}"

    runHook postInstall
  '';

  meta = {
    description = "JLCEDA Pro (EasyEDA Pro) PCB design desktop client";
    homepage = "https://pro.lceda.cn/";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "lceda-pro";
    platforms = [ "x86_64-linux" ];
  };
})
