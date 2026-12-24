{ pkgs, ... }:

{
  home.packages = with pkgs; [
    libreoffice-stable
    obsidian
    typora
    kdePackages.ghostwriter
    (pkgs.callPackage ../../local-deriv/zotero-bin.nix { })
    papers
    foliate
  ];
}
