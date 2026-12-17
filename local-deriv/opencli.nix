{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  importNpmLock,
}:

buildNpmPackage (finalAttrs: {
  pname = "opencli";
  version = "2.1.0";

  src = fetchFromGitHub {
    owner = "jackwener";
    repo = "opencli";
    rev = "d836bf7c008268e3dced62210fd3189e207916a8"; # v2.1.0
    hash = "sha256-kLnNviqM8ZEwUJhVWWDZi9wfd79gm8a0CG/tXjCwiuo=";
  };

  # Fetch each locked tarball by its upstream integrity hash, allowing Nix to
  # cache and retry downloads independently.
  npmDeps = importNpmLock { npmRoot = finalAttrs.src; };
  npmConfigHook = importNpmLock.npmConfigHook;

  # Upstream's install hooks migrate ~/.opencli and install completions.
  # Keep those out of the build, while retaining build-script lifecycle hooks
  # (prebuild-manifest compiles TypeScript before generating the adapter index).
  npmRebuildFlags = [ "--ignore-scripts" ];
  npmPackFlags = [ "--ignore-scripts" ];
  npmPruneFlags = [ "--ignore-scripts" ];

  meta = {
    description = "Expose websites as CLI commands using built-in adapters";
    homepage = "https://github.com/jackwener/opencli";
    license = lib.licenses.asl20;
    mainProgram = "opencli";
  };
})
