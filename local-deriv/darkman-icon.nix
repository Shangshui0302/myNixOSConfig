{
  lib,
  stdenvNoCC,
  imagemagick,
  noto-fonts-color-emoji,
}:

let
  # Reviewed U+1F307 RGBA master rendered with locked Pango 1.58.2 and
  # Noto Color Emoji 2.051. Vendored to avoid host fontconfig selecting
  # monochrome fallback glyphs during sandboxed builds.
  master = ../assets/darkman-sunset.png;
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "darkman-icon";
  version = "1";
  src = master;

  dontUnpack = true;
  dontBuild = true;

  nativeBuildInputs = [ imagemagick ];

  installPhase = ''
    runHook preInstall

    for size in 512 256; do
      install -d "$out/share/icons/hicolor/''${size}x''${size}/apps"
      magick ${master} -resize "''${size}x''${size}" \
        -background none -gravity center -extent "''${size}x''${size}" \
        "$out/share/icons/hicolor/''${size}x''${size}/apps/darkman.png"
    done

    install -Dm644 ${noto-fonts-color-emoji.src}/LICENSE \
      "$out/share/licenses/${finalAttrs.pname}/OFL.txt"
    install -Dm644 ${noto-fonts-color-emoji.src}/third_party/color_emoji/LICENSE \
      "$out/share/licenses/${finalAttrs.pname}/Apache-2.0.txt"

    runHook postInstall
  '';

  meta = {
    description = "Locally rendered sunset emoji icon for Toggle darkman";
    homepage = "https://gitlab.com/WhyNotHugo/darkman";
    license = noto-fonts-color-emoji.meta.license;
    platforms = lib.platforms.linux;
  };
})
