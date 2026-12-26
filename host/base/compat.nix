{ pkgs, ... }:

{
  # Temporary backport of nixpkgs PR #607236 for Clang 23.
  # Remove after the locked nixos-unstable includes this fix.
  nixpkgs.overlays = [
    (final: prev: {
      gnustep-base = prev.gnustep-base.overrideAttrs (old: {
        patches = old.patches ++ [
          # https://github.com/gnustep/libs-base/issues/589
          (prev.fetchpatch {
            url = "https://github.com/gnustep/libs-base/commit/bace6f54fd5fb882cb3adc79c87cc82d5c6d9c70.patch";
            hash = "sha256-+dYOpMulyB2A4O2yILrE0EhrerEmhmN1jY4xwgdxcYo=";
          })
          # https://github.com/gnustep/libs-base/issues/809
          (prev.fetchpatch {
            url = "https://github.com/gnustep/libs-base/commit/4a61eee44f537e5f83f68d447c29a6e5b6e40fdc.patch";
            hash = "sha256-f3v4JxHnUnIoyfecXx4B051OKyWXLLpHrUZbP9N4WYI=";
          })
        ];
      });
    })
    # Temporary backport of nixpkgs PR #607232 for the Python 3.14 doc build.
    # Remove after the locked nixos-unstable includes this fix.
    (final: prev: {
      python314 = prev.python314.overrideAttrs (old: {
        passthru = old.passthru // {
          doc = old.passthru.doc.overrideAttrs (docOld: {
            # Sphinx resolves html_search_scorer relative to the working directory.
            preBuildSphinx = ''
              cd Doc
            '';
            sphinxRoot = ".";
          });
        };
      });
    })
    # Temporary backport of nixpkgs PR #607145 for QQ's avsdk/librtmp.so.
    # Remove after the locked nixos-unstable includes this fix.
    (final: prev: {
      qq = prev.qq.overrideAttrs (old: {
        buildInputs = old.buildInputs ++ [ prev.nettle_3 ];
      });
    })
  ];

  programs.nix-ld.enable = true;
  programs.nix-ld.libraries = with pkgs; [
    stdenv.cc.cc stdenv.cc.cc.lib zlib glib libGL freetype
    libX11 fontconfig fuse3 icu nss openssl curl expat libgcc
  ];
}
