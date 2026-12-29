{
  lib,
  stdenvNoCC,
  go-musicfox,
  imagemagick,
}:

let
  inherit (go-musicfox) src version;
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "go-musicfox-icon";
  inherit version src;

  dontUnpack = true;
  dontBuild = true;

  nativeBuildInputs = [ imagemagick ];

  installPhase = ''
    runHook preInstall

    # Reuse the locked nixpkgs source and its official 1024x1024 logo.
    for size in 512 256; do
      magick ${src}/previews/logo.png -resize "''${size}x''${size}" "musicfox-''${size}.png"
      install -Dm644 "musicfox-''${size}.png" \
        "$out/share/icons/hicolor/''${size}x''${size}/apps/musicfox.png"
    done

    install -Dm644 ${src}/LICENSE \
      "$out/share/licenses/${finalAttrs.pname}/LICENSE"

    runHook postInstall
  '';

  meta = {
    description = "Official launcher icons for go-musicfox";
    homepage = "https://github.com/go-musicfox/go-musicfox";
    license = go-musicfox.meta.license;
    platforms = lib.platforms.linux;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };
})
