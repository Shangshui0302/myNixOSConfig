if vim.loader then
  vim.loader.enable()
end

vim.g.mapleader = " "
vim.g.maplocalleader = " "
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

-- Plugins are installed by Home Manager, so startup does not clone or update
-- anything from the network.

-- ===== Themes =====
require("tokyonight").setup({ style = "night", transparent = true })
require("catppuccin").setup({ flavour = "mocha", transparent_background = true })
require("rose-pine").setup({ variant = "moon", styles = { transparency = true } })
require("kanagawa").setup({ transparent = true })

-- ===== UI =====
require("smear_cursor").setup({
  smear_between_buffers = true,
  smear_between_neighbor_lines = true,
  scroll_buffer_space = true,
  smear_insert_mode = true,
})

require("nvim-treesitter").setup({})
vim.api.nvim_create_autocmd("FileType", {
  callback = function(args)
    local buf = args.buf
    if not pcall(vim.treesitter.start, buf) then
      return
    end
    local lang = vim.treesitter.language.get_lang(vim.bo[buf].filetype)
    if lang and vim.treesitter.query.get(lang, "indents") then
      vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
    end
  end,
})

require("nvim-tree").setup({})
require("which-key").setup({
  spec = {
    { "<leader>b", group = "Buffer" },
    { "<leader>c", group = "Code" },
    { "<leader>f", group = "Find / File" },
    { "<leader>h", group = "Git Hunk" },
    { "<leader>q", group = "Quit" },
    { "<leader>r", group = "Refactor" },
    { "<leader>s", group = "Search / Snacks" },
    { "<leader>t", group = "Toggle / Terminal" },
    { "<leader>u", group = "UI" },
    { "<leader>w", group = "Window" },
  },
})
require("conform").setup({
  formatters_by_ft = { lua = { "stylua" } },
  format_on_save = function()
    return { timeout_ms = 500, lsp_format = "fallback" }
  end,
})
require("nvim-autopairs").setup({})
require("ibl").setup({})
require("markview").setup({})
require("ts-comments").setup({})

require("gitsigns").setup({
  on_attach = function(bufnr)
    local gs = require("gitsigns")
    local map = function(k, v, d)
      vim.keymap.set("n", k, v, { buffer = bufnr, desc = d })
    end
    map("]c", gs.next_hunk, "Next hunk")
    map("[c", gs.prev_hunk, "Prev hunk")
    map("<leader>hs", gs.stage_hunk, "Stage hunk")
    map("<leader>hr", gs.reset_hunk, "Reset hunk")
    map("<leader>hp", gs.preview_hunk, "Preview hunk")
  end,
})

-- ===== Completion =====
do
  local cmp = require("cmp")
  local luasnip = require("luasnip")
  require("luasnip.loaders.from_vscode").lazy_load()

  cmp.setup({
    snippet = { expand = function(args) luasnip.lsp_expand(args.body) end },
    mapping = cmp.mapping.preset.insert({
      ["<C-b>"] = cmp.mapping.scroll_docs(-4),
      ["<C-f>"] = cmp.mapping.scroll_docs(4),
      ["<C-Space>"] = cmp.mapping.complete(),
      ["<C-e>"] = cmp.mapping.abort(),
      ["<CR>"] = cmp.mapping.confirm({ select = true }),
      ["<Tab>"] = cmp.mapping(function(fallback)
        if cmp.visible() then
          cmp.select_next_item()
        elseif luasnip.expand_or_jumpable() then
          luasnip.expand_or_jump()
        else
          fallback()
        end
      end, { "i", "s" }),
      ["<S-Tab>"] = cmp.mapping(function(fallback)
        if cmp.visible() then
          cmp.select_prev_item()
        elseif luasnip.jumpable(-1) then
          luasnip.jump(-1)
        else
          fallback()
        end
      end, { "i", "s" }),
    }),
    sources = cmp.config.sources({
      { name = "nvim_lsp" },
      { name = "luasnip" },
      { name = "buffer" },
      { name = "nvim_lua" },
      { name = "async_path" },
    }),
  })

  local cmp_autopairs = require("nvim-autopairs.completion.cmp")
  cmp.event:on("confirm_done", cmp_autopairs.on_confirm_done())
end

-- ===== Dashboard =====
local dashboard_actions = {
  { icon = "", key = "f", desc = "Find File", action = ":lua Snacks.picker.files()" },
  { icon = "", key = "e", desc = "Browse Files", action = ":NvimTreeToggle" },
  { icon = "", key = "n", desc = "New File", action = ":ene | startinsert" },
  { icon = "", key = "g", desc = "Find Text", action = ":lua Snacks.picker.grep()" },
  { icon = "", key = "r", desc = "Recent Files", action = ":lua Snacks.picker.recent()" },
  { icon = "", key = "q", desc = "Quit", action = ":qa" },
}

local dashboard_menu_width = math.floor(64 / ((1 + math.sqrt(5)) / 2))
local function dashboard_menu()
  local items = {}
  for _, item in ipairs(dashboard_actions) do
    local key = "[" .. item.key .. "]"
    local label_width = vim.api.nvim_strwidth(item.icon) + 1 + vim.api.nvim_strwidth(item.desc)
    local key_width = vim.api.nvim_strwidth(key)
    local gap = math.max(2, dashboard_menu_width - label_width - key_width)
    local right_padding = math.max(0, dashboard_menu_width - label_width - gap - key_width)
    items[#items + 1] = {
      text = {
        { item.icon, hl = "icon" },
        { " " .. item.desc, hl = "desc" },
        { (" "):rep(gap), width = gap },
        { key, hl = "key" },
        { (" "):rep(right_padding), width = right_padding },
      },
      key = item.key,
      action = item.action,
      align = "center",
      padding = 1,
    }
  end
  return items
end

require("snacks").setup({
  -- A module only runs when its table is present here; snacks enables every
  -- table it receives. Delete a line to switch that module off again.
  bigfile = { enabled = true, size = 1.5 * 1024 * 1024 },
  quickfile = { enabled = true },
  notifier = { enabled = true, timeout = 3000 },
  input = { enabled = true },
  words = { enabled = true, debounce = 150 },
  -- Treesitter scope: `ii`/`ai` textobjects and `[i`/`]i` jumps come with it.
  scope = { enabled = true },
  terminal = { enabled = true },
  scratch = { enabled = true },
  rename = { enabled = true },
  bufdelete = { enabled = true },
  -- Fuzzy finder that replaced Telescope: files, grep, buffers, LSP, git, help.
  picker = { enabled = true },
  -- Dim everything outside the cursor scope; zen toggles it per window.
  dim = { enabled = true },
  -- Animation primitives used by dim (and by scroll/indent if they get enabled).
  animate = { enabled = true },
  zen = { enabled = true },
  -- Registry behind the zen and dim toggles.
  toggle = { enabled = true },
  -- Sign/fold/git column rendered by snacks instead of the plain sign column.
  statuscolumn = { enabled = true },
  -- Smooth scrolling; <leader>ua turns the underlying animations off.
  scroll = { enabled = true },
  dashboard = {
    enabled = true,
    width = 64,
    sections = {
      {
        section = "terminal",
        -- 黍（Shu）头像：assets/ascii_art/shu/shu-halo-halfblock-22h.txt，22x44，
        -- 按 Foot 所用 Iosevka 2.5:1 单元纵横比校准，24 位真彩（半块主体 + 盲文光环）。
        -- 通过整块左缩进 indent=10 在 64 列面板中居中，与下方菜单对齐。
        cmd = 'cat "$HOME/.config/nvim/art/shu-halo-halfblock-22h.txt"',
        height = 23,
        width = 44,
        indent = 10,
        padding = 2,
        -- Snacks caches the job output in ~/.cache/nvim/snacks keyed by cmd and cwd
        -- and only saves it once the job exits; the art is static, so keep the
        -- cached render ~forever instead of the 3600s default.
        ttl = 86400 * 365,
      },
      dashboard_menu,
    },
  },
})

vim.api.nvim_create_autocmd("User", {
  pattern = "SnacksDashboardOpened",
  callback = function()
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      local buf = vim.api.nvim_win_get_buf(win)
      if vim.bo[buf].filetype == "snacks_dashboard" then
        local winhighlight = vim.api.nvim_get_option_value("winhighlight", { win = win })
        for _, group in ipairs({ "Cursor", "TermCursor", "CursorLine" }) do
          if not winhighlight:find(group .. ":", 1, true) then
            winhighlight = winhighlight .. "," .. group .. ":SnacksDashboardNormal"
          end
        end
        vim.api.nvim_set_option_value("winhighlight", winhighlight, { win = win })
      end
    end
  end,
})
-- ===== LSP (built-in, Neovim 0.11+) =====
vim.lsp.config("*", {
  capabilities = require("cmp_nvim_lsp").default_capabilities(),
})

vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(args)
    local map = function(keys, func, desc)
      vim.keymap.set("n", keys, func, { buffer = args.buf, desc = desc })
    end
    map("gd", vim.lsp.buf.definition, "[G]o to [D]efinition")
    -- Keep Neovim 0.11+ built-in grr/gri/grt/grn/gra free of a `gr` prefix delay.
    map("K", vim.lsp.buf.hover, "Hover")
    map("<leader>rn", vim.lsp.buf.rename, "[R]e[n]ame")
    map("<leader>ca", vim.lsp.buf.code_action, "[C]ode [A]ction")
  end,
})

vim.lsp.config("lua_ls", {
  settings = {
    Lua = {
      runtime = { version = "LuaJIT" },
      diagnostics = { globals = { "vim", "Snacks" } },
      workspace = { checkThirdParty = false },
    },
  },
})

-- html/cssls come from programs.neovim.extraPackages; the rest are installed
-- in the user profile by home/dev/tools.nix.
vim.lsp.enable({
  "html",
  "cssls",
  "nixd",
  "lua_ls",
  "bashls",
  "clangd",
  "pyright",
  "rust_analyzer",
  "gopls",
  "ts_ls",
  "jsonls",
  "yamlls",
  "taplo",
})

-- ===== Options =====
vim.opt.clipboard = "unnamedplus"
vim.opt.cursorline = true
vim.opt.cursorlineopt = "number"
vim.opt.fillchars:append({ eob = " " })
vim.opt.expandtab = true
vim.opt.shiftwidth = 2
vim.opt.tabstop = 2
vim.opt.softtabstop = 2
vim.opt.smartindent = true
vim.opt.ignorecase = true
vim.opt.smartcase = true
vim.opt.mouse = "a"
vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.signcolumn = "yes"
vim.opt.splitbelow = true
vim.opt.splitright = true
vim.opt.undofile = true
vim.opt.updatetime = 250
vim.opt.timeoutlen = 400

-- ===== Keymaps =====
vim.keymap.set("n", ";", ":", { desc = "Enter command mode" })
vim.keymap.set("n", "<Esc>", "<cmd>nohlsearch<cr>", { desc = "Clear search highlight" })

-- Picker
vim.keymap.set("n", "<leader>ff", function() Snacks.picker.files() end, { desc = "Find Files" })
vim.keymap.set("n", "<leader>fg", function() Snacks.picker.grep() end, { desc = "Live Grep" })
vim.keymap.set("n", "<leader>fb", function() Snacks.picker.buffers() end, { desc = "Buffers" })
vim.keymap.set("n", "<leader>fh", function() Snacks.picker.help() end, { desc = "Help Tags" })
vim.keymap.set("n", "<leader>fw", function() Snacks.picker.grep_word() end, { desc = "Grep word" })
vim.keymap.set("n", "<leader>fr", function() Snacks.picker.recent() end, { desc = "Recent files" })
vim.keymap.set("n", "<leader>fk", function() Snacks.picker.keymaps() end, { desc = "Keymaps" })
vim.keymap.set("n", "<leader>fc", function() Snacks.picker.commands() end, { desc = "Commands" })
vim.keymap.set("n", "<leader>s/", function() Snacks.picker.lines() end, { desc = "Find in buffer" })
vim.keymap.set("n", "<leader>fp", function() Snacks.picker.pick() end, { desc = "All sources" })

-- File tree
vim.keymap.set("n", "<C-n>", "<cmd>NvimTreeToggle<cr>", { desc = "Toggle file tree" })
vim.keymap.set("n", "<leader>e", "<cmd>NvimTreeToggle<cr>", { desc = "Toggle file tree" })

-- Buffer
-- snacks.bufdelete keeps the window layout, so <leader>bd no longer reshuffles splits.
vim.keymap.set("n", "<leader>bd", function() Snacks.bufdelete() end, { desc = "Delete buffer" })
vim.keymap.set("n", "<leader>bo", function() Snacks.bufdelete.other() end, { desc = "Delete other buffers" })
vim.keymap.set("n", "<leader>bn", "<cmd>bnext<cr>", { desc = "Next buffer" })
vim.keymap.set("n", "<leader>bp", "<cmd>bprev<cr>", { desc = "Prev buffer" })
vim.keymap.set("n", "<leader><leader>", "<cmd>e #<cr>", { desc = "Last buffer" })

-- Window
vim.keymap.set("n", "<C-h>", "<C-w>h", { desc = "Go to left window" })
vim.keymap.set("n", "<C-j>", "<C-w>j", { desc = "Go to lower window" })
vim.keymap.set("n", "<C-k>", "<C-w>k", { desc = "Go to upper window" })
vim.keymap.set("n", "<C-l>", "<C-w>l", { desc = "Go to right window" })
vim.keymap.set("n", "<leader>wv", "<cmd>vsplit<cr>", { desc = "Split vertical" })
vim.keymap.set("n", "<leader>ws", "<cmd>split<cr>", { desc = "Split horizontal" })
vim.keymap.set("n", "<leader>wq", "<cmd>close<cr>", { desc = "Close window" })

-- File
vim.keymap.set("n", "<leader>fs", "<cmd>w<cr>", { desc = "Save file" })

-- Toggle
vim.keymap.set("n", "<leader>tn", "<cmd>set nu!<cr>", { desc = "Line numbers" })
vim.keymap.set("n", "<leader>tr", "<cmd>set rnu!<cr>", { desc = "Relative numbers" })
vim.keymap.set("n", "<leader>tw", "<cmd>set wrap!<cr>", { desc = "Line wrap" })

-- Quit
vim.keymap.set("n", "<leader>qq", "<cmd>qa<cr>", { desc = "Quit nvim" })

-- Snacks
vim.keymap.set("n", "<leader>.", function() Snacks.scratch() end, { desc = "Toggle scratch buffer" })
vim.keymap.set("n", "<leader>tt", function() Snacks.terminal() end, { desc = "Toggle terminal" })
vim.keymap.set("n", "<leader>sn", function() Snacks.notifier.show_history() end, { desc = "Notification history" })
vim.keymap.set("n", "<leader>cR", function() Snacks.rename.rename_file() end, { desc = "Rename file" })
vim.keymap.set("n", "<leader>z", function() Snacks.zen() end, { desc = "Zen mode" })
vim.keymap.set("n", "<leader>Z", function() Snacks.zen.zoom() end, { desc = "Zoom window" })
vim.keymap.set("n", "<leader>ud", function() Snacks.toggle.dim():toggle() end, { desc = "Toggle dimming" })
vim.keymap.set("n", "<leader>ua", function() Snacks.toggle.animate():toggle() end, { desc = "Toggle animations" })

-- ===== Theme picker (live preview) =====
-- The colorschemes source previews each theme while the cursor moves and
-- applies the selected one on confirm.
vim.keymap.set("n", "<leader>tC", function() Snacks.picker.colorschemes() end, { desc = "Theme browser (live)" })

-- ===== Colorscheme =====
vim.opt.termguicolors = true
vim.opt.background = "dark"

-- Neovim is rendered inside Foot (always dark). Transparent highlight groups
-- let Foot's existing terminal alpha/blur show through instead of painting a
-- second opaque pane, while Matugen supplies the dark wallpaper accents.
local matugen_palette_path = vim.fn.expand("~/.cache/matugen/nvim-colors.lua")
local matugen_colors = {}

local function load_matugen_colors()
  local ok, palette = pcall(dofile, matugen_palette_path)
  matugen_colors = ok and type(palette) == "table" and palette or {}
end

local function palette_color(name, fallback)
  return matugen_colors[name] or fallback
end

load_matugen_colors()

local transparent_groups = {
  "Normal", "NormalNC", "NormalFloat", "FloatBorder", "FloatTitle",
  "SignColumn", "FoldColumn", "LineNr", "LineNrAbove", "LineNrBelow",
  "CursorLineNr", "EndOfBuffer", "MsgArea", "StatusLine", "StatusLineNC",
  "WinSeparator", "NvimTreeNormal", "NvimTreeNormalNC", "NvimTreeEndOfBuffer",
  "SnacksDashboardNormal", "SnacksDashboardNormalNC",
  "SnacksDashboardHeader", "SnacksDashboardIcon", "SnacksDashboardKey",
  "SnacksDashboardDesc", "SnacksDashboardFooter",
}

local function apply_transparency()
  for _, group in ipairs(transparent_groups) do
    local hl = vim.api.nvim_get_hl(0, { name = group, link = false })
    hl.bg = "none"
    vim.api.nvim_set_hl(0, group, hl)
  end

  -- Keep secondary UI text bright over Foot's translucent dark background
  -- instead of dark slate/navy tones that blend into the wallpaper.
  local muted_fg = palette_color("outline", "#8a919c")
  local bright_muted_fg = palette_color("on_surface_variant", "#b8c0d0")
  local primary_fg = palette_color("primary", "#9bcbff")

  local comment_hl = vim.api.nvim_get_hl(0, { name = "Comment", link = false })
  comment_hl.fg = bright_muted_fg
  vim.api.nvim_set_hl(0, "Comment", comment_hl)

  for _, group in ipairs({
    "LineNr", "LineNrAbove", "LineNrBelow",
    "NonText", "Whitespace", "SpecialKey",
    "WinSeparator", "FloatBorder", "IblIndent",
  }) do
    local hl = vim.api.nvim_get_hl(0, { name = group, link = false })
    hl.fg = muted_fg
    vim.api.nvim_set_hl(0, group, hl)
  end

  vim.api.nvim_set_hl(0, "CursorLineNr", { fg = primary_fg, bg = "none", bold = true })

  local dashboard_colors = {
    SnacksDashboardIcon = "primary",
    SnacksDashboardDesc = "on_surface",
    SnacksDashboardKey = "secondary",
    SnacksDashboardFooter = "tertiary",
  }
  for group, color in pairs(dashboard_colors) do
    local hl = vim.api.nvim_get_hl(0, { name = group, link = false })
    hl.fg = palette_color(color, hl.fg)
    hl.bold = true
    vim.api.nvim_set_hl(0, group, hl)
  end
end

vim.api.nvim_create_autocmd("ColorScheme", {
  callback = function()
    if vim.g.colors_name ~= "matugen" then
      apply_transparency()
    end
  end,
})
vim.cmd.colorscheme("matugen")

-- ===== Starship-inspired statusline =====
-- Keep the editing-relevant parts of Starship; shell-only modules such as
-- cmd_duration, battery, Docker context, and language runtimes stay in the shell.
local function starship_colors()
  return {
    dark = palette_color("on_primary", "#101418"),
    green = palette_color("primary", "#abe15b"),
    blue = palette_color("secondary", "#33adff"),
    purple = palette_color("tertiary", "#bb88ee"),
    -- Avoid Material3 dark *_container tokens (tone 30) for foreground labels;
    -- use bright on_*_container tokens (tone 90) so text stays legible over Foot.
    yellow = palette_color("on_secondary_container", "#ffd242"),
    red = palette_color("error", "#ff2740"),
    cyan = palette_color("on_primary_container", "#5fafd7"),
    white = palette_color("on_surface", "#e0e2e8"),
  }
end

local function nvim_mode()
  return ({
    n = "NORMAL",
    no = "NORMAL",
    i = "INSERT",
    ic = "INSERT",
    v = "VISUAL",
    V = "V-LINE",
    ["\22"] = "V-BLOCK",
    c = "COMMAND",
    R = "REPLACE",
    t = "TERMINAL",
  })[vim.fn.mode()] or vim.fn.mode():upper()
end

local function cwd()
  return "󰉋 " .. vim.fn.fnamemodify(vim.fn.getcwd(), ":~")
end

local function nix_shell()
  return " " .. (vim.env.IN_NIX_SHELL or "")
end

local function clock()
  return os.date("󰥔 %H:%M")
end

local function setup_lualine()
  local colors = starship_colors()
  local starship_theme = {
    normal = {
      a = { fg = colors.dark, bg = colors.green, gui = "bold" },
      b = { fg = colors.purple, bg = "none", gui = "bold" },
      c = { fg = colors.white, bg = "none" },
    },
    insert = {
      a = { fg = colors.dark, bg = colors.blue, gui = "bold" },
      b = { fg = colors.purple, bg = "none", gui = "bold" },
      c = { fg = colors.white, bg = "none" },
    },
    visual = {
      a = { fg = colors.dark, bg = colors.purple, gui = "bold" },
      b = { fg = colors.purple, bg = "none", gui = "bold" },
      c = { fg = colors.white, bg = "none" },
    },
    replace = {
      a = { fg = colors.dark, bg = colors.red, gui = "bold" },
      b = { fg = colors.purple, bg = "none", gui = "bold" },
      c = { fg = colors.white, bg = "none" },
    },
    command = {
      a = { fg = colors.dark, bg = colors.yellow, gui = "bold" },
      b = { fg = colors.purple, bg = "none", gui = "bold" },
      c = { fg = colors.white, bg = "none" },
    },
    inactive = {
      a = { fg = colors.cyan, bg = "none" },
      b = { fg = colors.purple, bg = "none" },
      c = { fg = colors.white, bg = "none" },
    },
  }

  require("lualine").setup({
    options = {
      theme = starship_theme,
      globalstatus = true,
      icons_enabled = true,
      component_separators = { left = "│", right = "│" },
      section_separators = { left = "", right = "" },
    },
    sections = {
      lualine_a = {
        { nvim_mode, padding = { left = 1, right = 1 } },
      },
      lualine_b = {
        { cwd, color = { fg = colors.blue, gui = "bold" } },
        { "branch", icon = " ", color = { fg = colors.purple, gui = "bold" } },
        { "diff", symbols = { added = "+", modified = "!", removed = "-" }, color = { fg = colors.yellow, gui = "bold" } },
        { "diagnostics", symbols = { error = "✘ ", warn = "▲ ", info = "● ", hint = "⚑ " } },
      },
      lualine_c = {
        { "filename", path = 1, symbols = { modified = "●", readonly = "" } },
      },
      lualine_x = {
        { nix_shell, cond = function() return vim.env.IN_NIX_SHELL ~= nil end, color = { fg = colors.blue, gui = "bold" } },
        { "filetype", color = { fg = colors.cyan } },
      },
      lualine_y = { "progress" },
      lualine_z = {
        { clock },
        "location",
      },
    },
  })
end

setup_lualine()

vim.api.nvim_create_user_command("MatugenReload", function()
  load_matugen_colors()
  if vim.g.colors_name == "matugen" then
    vim.cmd.colorscheme("matugen")
  else
    apply_transparency()
  end
  setup_lualine()
  require("lualine").refresh()
  vim.cmd("redrawstatus")
end, { desc = "Reload Matugen palette" })
