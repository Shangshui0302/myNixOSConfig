{ pkgs, ... }:

let
  vimPlugins = with pkgs.vimPlugins; [
    snacks-nvim
    lualine-nvim
    catppuccin-nvim
    rose-pine
    tokyonight-nvim
    kanagawa-nvim
    smear-cursor-nvim
    nvim-web-devicons
    (nvim-treesitter.withPlugins (p: with p; [
      bash
      css
      html
      json
      lua
      markdown
      nix
      regex
      toml
      vim
      vimdoc
      yaml
    ]))
    nvim-lspconfig
    nvim-cmp
    cmp-nvim-lsp
    cmp-buffer
    cmp-nvim-lua
    cmp-async-path
    luasnip
    friendly-snippets
    nvim-tree-lua
    which-key-nvim
    conform-nvim
    gitsigns-nvim
    nvim-autopairs
    indent-blankline-nvim
    markview-nvim
    ts-comments-nvim
  ];
in
{
  programs.neovim = {
    enable = true;
    package = pkgs.neovim-unwrapped;
    withNodeJs = false;
    withPython3 = false;
    withRuby = false;
    plugins = vimPlugins;
    initLua = builtins.readFile ./nvim/init.lua;
    extraPackages = with pkgs; [
      stylua
      # html/cssls language servers; nvim-lspconfig launches the *-language-server
      # commands, which both packages also provide under that name.
      vscode-html-languageserver
      vscode-css-languageserver
    ];
  };

  # 独立深色 Matugen 配色主题（:colorscheme matugen）。
  xdg.configFile."nvim/colors/matugen.lua".source = ./nvim/colors/matugen.lua;

  # 黍（Shu）头像素材（22×44，按 Iosevka 2.5:1 字形比例校准），dashboard 用 `cat` 输出。
  xdg.configFile."nvim/art/shu-halo-halfblock-22h.txt".source =
    ../../assets/ascii_art/shu/shu-halo-halfblock-22h.txt;

  xdg.desktopEntries.nvim = {
    name = "Neovim";
    genericName = "Text Editor";
    exec = "foot -e nvim %F";
    terminal = false;
    icon = "nvim";
    categories = [ "Utility" "TextEditor" ];
    mimeType = [
      "text/plain" "text/markdown" "text/x-nix"
      "text/x-python" "text/x-shellscript"
      "application/json" "application/toml" "application/x-yaml"
    ];
  };

  xdg.mimeApps.defaultApplications = {
    "text/plain" = "nvim.desktop";
    "text/markdown" = "nvim.desktop";
    "text/x-nix" = "nvim.desktop";
    "application/json" = "nvim.desktop";
    "application/toml" = "nvim.desktop";
  };
}
