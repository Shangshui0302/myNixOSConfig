{ ... }:

{
  # Install Zed through HM's native module. No userSettings/userKeymaps/
  # extensions here: mutable* options stay at their default true, so an empty
  # config writes nothing and Zed keeps owning ~/.config/zed.
  programs.zed-editor.enable = true;
}
