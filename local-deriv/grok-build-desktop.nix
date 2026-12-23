{
  lib,
  buildVscode,
  fetchurl,
  appimageTools,
  ripgrep,
  commandLineArgs ? "",
}:

# Grok Build Desktop is the rebranded Cursor AppImage. nixpkgs `code-cursor`
# still packages the pre-rebrand 3.27 layout; 3.30+ ships rg under
# `@cursor/ripgrep-<platform>/bin/rg`. Keep the vscodeVersion cap from
# nixpkgs so `buildVscode` looks at `@vscode/ripgrep/bin/rg` and does not
# hardcode `$out/lib/vscode` in postFixup. A dummy file satisfies that
# lookup; the real binary is then replaced with nixpkgs ripgrep.
let
  pname = "grok-build-desktop";
  version = "3.35.19";
  # Official stable AppImage commit from the Cursor download API.
  # product.json reports a nearby commit with a different suffix.
  commit = "ce2cef4f36f84f4b6763c85bedfaa51fca51ce9c";

  src = fetchurl {
    url = "https://downloads.cursor.com/production/${commit}/linux/x64/Cursor-${version}-x86_64.AppImage";
    hash = "sha256-rMXedIBH/RonbF09kT51qOrMfDgczv5S6p4NyTn9o0s=";
  };

  oldRipgrep = "resources/app/node_modules/@vscode/ripgrep/bin/rg";
  cursorRipgrep = "resources/app/node_modules/@cursor/ripgrep-linux-x64/bin/rg";
in
(buildVscode {
  inherit pname version commandLineArgs;

  vscodeVersion = "1.121.0";

  executableName = "cursor";
  longName = "Grok Build";
  shortName = "cursor";
  libraryName = "cursor";
  iconName = "cursor";

  src = appimageTools.extract {
    inherit pname version src;
  };

  sourceRoot = "${pname}-${version}-extracted/usr/share/cursor";

  tests = { };

  # Locked buildVscode requires this argument. Do not add an updater until
  # the official stable download path has been proven across upgrades.
  updateScript = null;

  # Cursor ships a launcher script that resolves its own VSCODE_PATH.
  patchVSCodePath = false;

  meta = {
    description = "Grok Build desktop editor (official Cursor AppImage)";
    homepage = "https://cursor.com";
    changelog = "https://cursor.com/changelog";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "cursor";
  };
}).overrideAttrs
  (oldAttrs: {
    prePatch = (oldAttrs.prePatch or "") + ''
      mkdir -p "$(dirname "${oldRipgrep}")"
      touch "${oldRipgrep}"
    '';

    postPatch = (oldAttrs.postPatch or "") + ''
      rm "${oldRipgrep}"
      rm "${cursorRipgrep}"
      ln -s ${lib.getExe ripgrep} "${cursorRipgrep}"
    '';

    autoPatchelfIgnoreMissingDeps = (oldAttrs.autoPatchelfIgnoreMissingDeps or [ ]) ++ [
      "libc.musl-*.so.*" # musl-based node modules are not used on glibc systems
    ];

    preFixup = (oldAttrs.preFixup or "") + ''
      sed -i 's|^MimeType=\(.*\)$|MimeType=\1;application/x-cursor-workspace;|' \
        $out/share/applications/cursor.desktop
    '';

    postInstall = (oldAttrs.postInstall or "") + ''
      install -Dm644 ../mime/packages/cursor-workspace.xml -t $out/share/mime/packages
      rm -f $out/lib/cursor/resources/appimageupdatetool.AppImage
      ln -s cursor $out/bin/grok-build
    '';
  })
