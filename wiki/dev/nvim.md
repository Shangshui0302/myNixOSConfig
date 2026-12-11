---
title: Neovim
category: dev
tags: [nvim, editor, lsp, snacks, lualine, picker]
updated: 2026-12-11
---

# Neovim 使用指南

> **目录**
> 1. [基本概念](#基本概念)
> 2. [启动导航页](#启动导航页)
> 3. [基础操作](#基础操作)
> 4. [Leader 键菜单](#leader-键菜单)
> 5. [插件详解](#插件详解)
> 6. [哪些插件需要我配置？](#哪些插件需要我配置)
> 7. [常用工作流](#常用工作流)
> 8. [插件管理](#插件管理)
> 9. [故障排查](#故障排查)
> 10. [相关链接](#相关链接)

本机 Neovim 配置基于 kickstart 风格 (`~/.config/nvim/init.lua`)，由 Home Manager 管理；Neovim 本体、插件与辅助工具取自基础包集 `pkgs`，启动时不会联网克隆或更新插件。

## 启动导航页

直接运行 `nvim`（不带文件参数）会进入 Snacks dashboard：上方用 `cat` 直接输出黍（Shu）头像素材 `assets/ascii_art/shu/shu-halo-halfblock-22h.txt`（22×44，按 Foot 所用 Iosevka 2.5:1 字形比例校准，半块主体 + 盲文光环 24 位真彩，颜色烤在图里、不跟主题；通过 `width = 44`、`indent = 10` 在 64 列面板中整块居中）。下方提供按黄金分割比例收窄并居中的常用入口菜单；菜单使用统一行距和粗体显示并隐藏光标块。启动页不显示额外标题或标语，也不会显示终端进程退出提示。打开具体文件时会直接进入编辑器，不显示启动页。

| 按键 | 入口 | 作用 |
|------|------|------|
| `f` | Find file | 用 picker 查找文件 |
| `e` | Browse files | 打开 nvim-tree 文件浏览器 |
| `n` | New file | 创建空缓冲区并进入插入模式 |
| `g` | Live grep | 在项目中全文搜索 |
| `r` | Recent files | 打开最近使用的文件 |
| `q` | Quit | 退出 Neovim |

启动页的图像和按钮由 `home/dev/nvim/init.lua` 配置，图文件是 `assets/ascii_art/shu/shu-halo-halfblock-22h.txt`，由 `home/dev/nvim.nix` 装到 `~/.config/nvim/art/`；修改后需要经 Nix 应用才会生效。

图像输出由 Snacks 缓存到 `~/.cache/nvim/snacks/*.txt`，缓存键是命令加当前目录，`ttl` 设成一年，因此 `cat` 只在某个目录第一次打开启动页时运行一次，之后直接读缓存、不再启动进程。改 `init.lua` 里的命令会换缓存键、自动重新渲染；只有在同一路径替换了图文件内容时才需要手动删掉缓存目录。缓存键含目录，所以换目录打开会各渲染一次。

图是带内部缩进的整块画，渲染时通过 `indent = 10` 整块统一左偏移居中；不要用逐行居中（`align="center"`），否则行宽不等时每行被推不同距离，画面会歪斜。`assets/ascii_art/shu/` 另存了四份同样按 Iosevka 2.5:1 比例校准的备选：`shu-halo-halfblock-24h.txt`（24×48 更高半块真彩）、`shu-halo-braille-color-22h.txt`（22×44 仅前景盲文真彩）、`shu-halo-braille-20h.txt`（20×40 单色盲文线稿）、`shu-halo-braille-16h.txt`（16×32 矮窗单色盲文线稿）。换图时改 `init.lua` 里那段 `cmd`、`height`、`width` 和 `indent` 即可，`chafa` 已不再需要。

默认主题是独立编写的 `matugen`（`home/dev/nvim/colors/matugen.lua`，由 HM 装到 `~/.config/nvim/colors/matugen.lua`）：由于 Foot 终端背景固定为深色，主桌面 `theme-apply` 与 NextKDE `kos-colors` 均固定向 Neovim 发布深色 Matugen 色板（`~/.cache/matugen/nvim-colors.lua`，浅色模式不切换为浅色字）。`matugen` 主题将所有编辑/UI 背景设为透明交给 Foot，语法、注释、行号、分隔线、补全、Treesitter、Snacks、NvimTree、Markview 与状态栏统一采用亮色高对比前景，减少暗底深字。`primary` 用于函数/标题/图标/当前行号和 Normal 状态，`secondary` 用于属性/快捷键和 Insert 状态，`tertiary` 用于关键字和 Visual 状态，`error` 用于错误和 Replace 状态，`on_secondary_container` / `on_primary_container` 用于 Diff、Command 与文件类型高亮。壁纸变化后重启 Neovim，或在已打开的实例执行 `:MatugenReload` 重新加载主题与状态栏。

### 与 Foot 的透明毛玻璃

Neovim 本身只负责绘制透明背景，实际的半透明和模糊由 Foot 与窗口管理器提供：

- 当前默认使用自定义深色主题 `matugen`（固定 `background = "dark"`），编辑区、浮动窗口、文件树、picker 和 Snacks dashboard 的背景设为透明；也仍可通过 `<leader>tC` 切换 `tokyonight`、`catppuccin`、`rose-pine`、`kanagawa`（`ColorScheme` 自动命令会自动为它们保持透明和亮化弱化字色）。
- Foot 的暗色配置使用 `alpha = 0.55` 和 `blur = yes`，因此通过 `foot -e nvim` 启动时会沿用终端的毛玻璃背景。
- 透明效果依赖 Foot 和 compositor；从不支持透明/模糊的终端启动时，Neovim 只会显示终端的普通背景。

如果切换主题，`ColorScheme` 自动命令会再次应用透明背景；仍有不透明区域时先确认实际运行在 Foot 中。

## 基本概念

### CapsLock = Esc

CapsLock 已全局映射为 Esc（通过 Hyprland `kb_options: caps:escape`）。按 CapsLock 等于按 Esc，不需要 `jk` 了。

### 模式（Mode）

Neovim 是模态编辑器，有四种核心模式：

| 模式 | 进入方式 | 用途 |
|------|---------|------|
| **Normal** | `Esc` / `CapsLock` | 浏览、操作文本（默认模式） |
| **Insert** | `i` / `a` / `o` 等 | 输入文字 |
| **Visual** | `v` / `V` / `Ctrl+v` | 选中文本 |
| **Command** | `;` 或 `:` | 执行命令 |

### Leader 键

本配置的 Leader 键是 **Space**。按下 Space 后弹窗提示可用快捷键（which-key）。

---

## 基础操作

> 按键后的英文提示词帮助记忆：`d`(elete) = 删除，`y`(ank) = 复制，`p`(aste) = 粘贴，`i`(nsert) = 插入，`a`(ppend) = 追加，`o`(pen) = 新行，`w`(ord) = 单词，`b`(ack) = 回退，`u`(ndo) = 撤销

### 移动光标

| 按键 | 功能 |
|------|------|
| `h` / `j` / `k` / `l` | 左 / 下 / 上 / 右 |
| `w` / `b` | 下一个 / 上一个单词开头 (w=word, b=back) |
| `0` / `$` | 行首 / 行尾 |
| `gg` / `G` | 文件开头 / 末尾 (g=go) |
| `Ctrl+d` / `Ctrl+u` | 向下 / 上翻半页 (d=down, u=up) |

### 编辑

| 按键 | 助记 | 功能 |
|------|------|------|
| `i` | insert | 光标前进入插入模式 |
| `a` | append | 光标后进入插入模式 |
| `o` | open | 下方新建一行，进入插入模式 |
| `u` / `Ctrl+r` | undo / redo | 撤销 / 重做 |
| `dd` | delete | 删除当前行 |
| `yy` | yank | 复制当前行 |
| `p` | paste | 粘贴 |
| `x` | cut | 删除光标所在字符 |

### 窗口操作

| 按键 | 助记 | 功能 |
|------|------|------|
| `Ctrl+h` | left | 跳到左边窗口 |
| `Ctrl+j` | down | 跳到下面窗口 |
| `Ctrl+k` | up | 跳到上面窗口 |
| `Ctrl+l` | right | 跳到右边窗口 |

### 代码注释

| 按键 | 功能 |
|------|------|
| `gcc` | 注释 / 取消注释当前行 |
| `gc` + 动作 | 注释 / 取消注释目标区域（如 `gcip` 注释段落） |

### 自定义快捷键

| 按键 | 功能 |
|------|------|
| `;` | 进入命令行模式（等同于 `:`，少按一个 Shift） |
| `Esc` / `CapsLock` | 清除搜索高亮 |

---

## Leader 键菜单

> `<leader>` = Space 键。按下 Space 后 which-key 弹窗，**不需要背**，翻菜单就能找到。

### 文件与搜索 (f)

| 按键 | 功能 |
|------|------|
| `<leader>ff` | 按文件名搜索 |
| `<leader>fg` | 全文搜索 (grep) |
| `<leader>fw` | 搜索光标下的词 |
| `<leader>fb` | 已打开文件列表 |
| `<leader>fr` | 最近打开的文件 |
| `<leader>fh` | 搜索帮助文档 |
| `<leader>fk` | 搜索快捷键列表 |
| `<leader>fc` | 搜索命令列表 |
| `<leader>s/` | 当前文件内模糊搜索 |
| `<leader>fp` | picker 入口，列出所有可用搜索源 |

### 文件树 (e)

| 按键 | 功能 |
|------|------|
| `<leader>e` / `Ctrl+n` | 切换侧边文件树 |

### 缓冲区 (b)

| 按键 | 功能 |
|------|------|
| `<leader>bd` | 关闭当前文件（保留窗口布局） |
| `<leader>bo` | 关闭其他所有文件 |
| `<leader>bn` | 下一个文件 |
| `<leader>bp` | 上一个文件 |
| `<leader><leader>` | 切回上一个文件（最常用） |

### Snacks 工具

| 按键 | 功能 |
|------|------|
| `<leader>.` | 开关临时缓冲区（scratch，自动落盘） |
| `<leader>tt` | 开关终端窗口 |
| `<leader>sn` | 查看通知历史 |
| `<leader>cR` | 重命名当前文件（LSP 同步引用） |
| `<leader>z` | 开关专注模式（zen，自动开 dim） |
| `<leader>Z` | 只放大当前窗口 |
| `<leader>ud` | 开关作用域变暗 |
| `<leader>ua` | 开关动画 |
| `ii` / `ai` | 选中光标所在的最内层代码块（`yii` 复制、`dii` 删除） |
| `[i` / `]i` | 跳到当前作用域的顶部 / 底部 |

### 窗口 (w)

| 按键 | 功能 |
|------|------|
| `Ctrl+h/j/k/l` | 跳到左右下上窗口 |
| `<leader>wv` | 竖直拆分 |
| `<leader>ws` | 水平拆分 |
| `<leader>wq` | 关闭当前窗口 |

### 代码 LSP

LSP 在打开对应语言文件时按 `FileType` 自动激活。`nvim-lspconfig` 提供 Neovim 0.11+ 的 `vim.lsp.config` 定义，全局能力通过 `cmp_nvim_lsp.default_capabilities()` 注入。当前已启用：`html`、`cssls`（来自 `home/dev/nvim.nix` 的 `extraPackages`），以及 `nixd`、`lua_ls`、`bashls`、`clangd`、`pyright`、`rust_analyzer`、`gopls`、`ts_ls`、`jsonls`、`yamlls`、`taplo`（来自 `home/dev/tools.nix` 的 profile 包），全部随 flake 锁定版本，不再由 Neovim 自行下载。

| 按键 | 功能 |
|------|------|
| `gd` | 跳转到定义 |
| `grr` | 查找所有引用（Neovim 0.11+ 内置；另附 `gri` 实现、`grt` 类型定义、`grn` 重命名、`gra` 代码操作） |
| `K` | 查看符号文档 |
| `<leader>rn` | 重命名符号 |
| `<leader>ca` | 代码操作（快速修复） |

### 补全

输入时自动弹出。

| 按键 | 功能 |
|------|------|
| `Tab` / `Shift+Tab` | 下 / 上移动 |
| `Ctrl+Space` | 手动触发 |
| `Enter` | 确认 |
| `Ctrl+e` | 关闭 |

### Git (hunk)

| 按键 | 功能 |
|------|------|
| `]c` / `[c` | 下 / 上一个改动块 |
| `<leader>hs` | 暂存改动 |
| `<leader>hr` | 撤销改动 |
| `<leader>hp` | 预览改动 |

### 开关 (t)

| 按键 | 功能 |
|------|------|
| `<leader>tn` | 行号开关 |
| `<leader>tr` | 相对行号开关 |
| `<leader>tw` | 换行开关 |
| `<leader>tC` | 主题浏览器（实时预览） |

### 其他

| 按键 | 功能 |
|------|------|
| `<leader>fs` | 保存文件 |
| `<leader>qq` | 退出 nvim |

---

## 插件详解

> 大部分插件开箱即用。标 ⚙️ 的需要你手动配置。

### 主题（1 个内置自定义 + 4 个备选）

| 主题 | 变体 | 风格 |
|------|------|------|
| **matugen（默认）** | 固定深色透明 | 独立文件 `home/dev/nvim/colors/matugen.lua`，随壁纸 Matugen 深色色板变化，亮色前景 |
| tokyonight | night, storm, day, moon | 蓝紫冷色 |
| catppuccin | mocha, latte, frappe, macchiato | 暖灰底 |
| rose-pine | moon, dawn, main | 玫瑰暖色 |
| kanagawa | wave, dragon, lotus | 浮世绘复古 |

`<leader>tC` 打开 picker 的配色列表，**上下移动实时预览**，回车选中。默认加载自定义的 `matugen` 主题，背景透明以透出 Foot 的毛玻璃背景。

### snacks.nvim — 启动页与日常小工具

Snacks dashboard 只在无文件参数启动时显示，上方用 `cat` 输出黍（Shu）头像素材（结果按目录缓存，见[启动导航页](#启动导航页)），下方提供按黄金分割比例收窄并居中的查找文件、浏览文件、新建文件、全文搜索、最近文件和退出六个入口；不显示额外标语。入口和操作见[启动导航页](#启动导航页)。

除 dashboard 外还启用了下面这些模块。开关方式是 `home/dev/nvim/init.lua` 里 `require("snacks").setup` 表中的一个条目：写上就启用，删掉即关闭。

| 模块 | 作用 |
|------|------|
| `notifier` | 接管 `vim.notify`，通知叠在右上角，`<leader>sn` 查看历史 |
| `input` | 美化 `vim.ui.input` 输入框，`<leader>cR` 的重命名输入走它 |
| `bigfile` | 打开大于 1.5MB 的文件时关掉 treesitter 和语法高亮，`filetype` 变为 `bigfile` |
| `quickfile` | 超长单行文件（压缩产物等）跳过部分处理 |
| `words` | LSP 激活后高亮光标下符号的其他引用 |
| `scope` | 作用域文本对象 `ii` / `ai`，作用域跳转 `[i` / `]i`（取最内层块，不取整个函数） |
| `bufdelete` | `<leader>bd` 关文件时保留窗口布局，不再挤掉分屏 |
| `picker` | 模糊查找器，已取代 telescope；源覆盖文件、全文、缓冲区、帮助、命令、快捷键、当前文件行、配色 |
| `scratch` | `<leader>.` 临时缓冲区，按目录、分支、文件类型落盘到 `~/.local/share/nvim/scratch` |
| `terminal` | `<leader>tt` 开关一个可复用的终端窗口 |
| `rename` | `<leader>cR` LSP 感知的文件重命名，改动同步到引用 |
| `dim` | 光标所在作用域外变暗，启动时关闭，`<leader>ud` 开关 |
| `animate` | 动画库，供 dim 使用（将来 scroll/indent 也用），`<leader>ua` 开关 |
| `zen` | `<leader>z` 专注模式，`<leader>Z` 只放大当前窗口；进入时自动开 dim，退出时恢复原状态 |
| `toggle` | zen 和 dim 的开关注册表，无直接入口 |
| `statuscolumn` | 重画符号/数字/折叠那一列：行号保留，git 改动显示 `┃`，折叠显示 `v`，取代原来的 `signcolumn` |
| `scroll` | 平滑滚动，默认 200ms；连续按方向键时用 50ms 的短动画。`<leader>ua` 关掉动画后即为瞬时滚动 |

未启用的模块：`explorer`（与 nvim-tree 重复）、`indent`（与 ibl 重复）、`gitbrowse`、`gh`、`lazygit`。`image` 在 Foot 里用不了：snacks 走 Kitty 图形协议，Foot 只支持 sixel。`lazygit` 还需要额外安装 `lazygit` 二进制。

### lualine.nvim — Starship 风格状态栏

底部状态栏复用 Starship 的布局、配色语义和 Nerd Font 风格，但只保留 Neovim 能可靠判断的编辑上下文：模式、当前目录、Git 分支/改动、诊断、文件名、文件类型、Nix shell、时间和光标位置。颜色优先读取 Matugen 的深色 `nvim-colors.lua`，文件不存在时回退到固定 Starship 配色。OS、用户名/主机名、Python/Node/Rust/Docker 环境、命令耗时、电池和 shell 提示符仍留在 Starship 中。

### nvim-treesitter — 语法高亮

精准的代码高亮和智能缩进。预装解析器覆盖 `bash`、`css`、`html`、`json`、`lua`、`markdown`、`nix`、`regex`、`toml`、`vim`、`vimdoc`、`yaml`（含 `markdown_inline`）；解析器列表由 Nix 管理，增加语言时修改 `home/dev/nvim.nix`。`init.lua` 对任意 `FileType` 自动尝试启动 Treesitter，仅在存在 `indents` query 时才接管 `indentexpr`，避免覆盖 `vim`/`vimdoc` 等语言的内置缩进。

### nvim-tree.lua — 文件树 `⚙️`

侧边栏文件浏览器，`<leader>e` 或 `Ctrl+n` 开关。

| 操作 | 按键 |
|------|------|
| 打开文件/文件夹 | `Enter` |
| 新建文件 | `a` (add) |
| 删除 | `d` (delete) |
| 重命名 | `r` (rename) |

### snacks.picker — 模糊搜索

最常用的查找工具，全异步加载，文件多也不会卡。在 picker 窗口内：`Ctrl+j/k` 或 `j/k` 移动，`Enter` 打开，`Esc` 退出，`?` 看全部操作。

已映射的搜索入口：

| 按键 | 搜索内容 |
|------|---------|
| `<leader>ff` | 文件名 |
| `<leader>fg` | 全文 |
| `<leader>fw` | 光标下单词 |
| `<leader>fb` | 已打开文件 |
| `<leader>fr` | 最近文件 |
| `<leader>fh` | 帮助文档 |
| `<leader>fk` | 快捷键 |
| `<leader>fc` | 命令 |
| `<leader>s/` | 当前文件内 |

### which-key.nvim — 快捷键提示

按 `<leader>` 后自动弹窗显示可用快捷键，无需记忆。

### conform.nvim — 格式化 `⚙️`

保存时自动格式化。当前配置：`.lua` → `stylua`，其他文件通过 LSP 回退。

**你要改的**：给新语言加 formatter，在 `formatters_by_ft` 里加。比如要格式化 Python：

```lua
formatters_by_ft = {
  lua = { "stylua" },
  python = { "isort", "black" },
},
```

### 补全系统（nvim-cmp + 依赖）

| 插件 | 作用 | 需要配吗 |
|------|------|---------|
| nvim-cmp | 补全引擎核心 | 否 |
| cmp-nvim-lsp | LSP 补全（函数名、字段） | 否 |
| cmp-buffer | 文件中出现过的词 | 否 |
| cmp-async-path | 文件路径补全 | 否 |
| cmp-nvim-lua | Neovim Lua API | 否 |
| LuaSnip | 代码片段引擎 | 否 |
| friendly-snippets | 预置片段（if/for/fun 等） | 否 |

### 语言服务器来源

配置不使用 `mason.nvim`：服务器可执行文件来自 `home/dev/nvim.nix` 的 `extraPackages`（写入 wrapper 的 `PATH`）以及 `home/dev/tools.nix` 的用户 profile，版本全部随 `pkgs` 锁定，`~/.local/share/nvim/mason` 不再需要。新增语言时，确认服务器已在 `extraPackages` 或 `tools.nix` 中提供，再在 `init.lua` 的 `vim.lsp.enable` 列表中添加对应名称。

### nvim-lspconfig — LSP 配置

`nvim-lspconfig` 提供各服务器的默认 `cmd`、文件类型和根目录定义。当前配置通过 `vim.lsp.config("*", ...)` 注入 `cmp-nvim-lsp` 补全能力，为 `lua_ls` 配置 Neovim LuaJIT 全局变量，再用 `vim.lsp.enable` 统一启用已安装的 13 个服务器。

### gitsigns.nvim — Git 标记 `⚙️`

行号左侧显示 Git 状态：`┃` 绿=新增，`~` 橙=修改，`▸` 红=删除。

| 按键 | 功能 |
|------|------|
| `]c` | 跳到下一个 Git 改动块 |
| `[c` | 跳到上一个 Git 改动块 |
| `<leader>hs` | 暂存当前改动块 (stage hunk) |
| `<leader>hr` | 撤销当前改动块 (reset hunk) |
| `<leader>hp` | 预览当前改动块 (preview hunk) |

### nvim-autopairs — 括号配对

输入 `(` `{` `[` `"` 自动补后半。开箱即用。

### indent-blankline.nvim — 缩进线

代码块竖线对齐，帮助看清嵌套。开箱即用。

### markview.nvim — Markdown 预览

打开 `.md` 时自动渲染排版，标题/链接/代码块有独立配色。开箱即用。

### ts-comments.nvim — 代码注释

Treesitter 驱动的注释插件。`gcc` 注释/取消当前行，`gc` + 文本对象注释区域。开箱即用。

---
## 哪些插件需要我配置？

| 优先级 | 插件 | 什么时候要动 |
|--------|------|-------------|
| 必配 | `conform.nvim` | 每增加一个需要格式化的语言 |
| 必配 | LSP (`vim.lsp.config`) | 每增加一个需要代码提示的语言 |
| 选配 | `snacks.picker` | 想加更多搜索源或改 picker 键位时 |
| 选配 | `nvim-tree.lua` | 想改文件树行为时 |
| 按需 | `snacks.nvim` | 想改启动页图片/布局，或增删 snacks 模块时 |
| 按需 | `lualine.nvim` | 想修改底部状态栏组件或配色时 |
| 按需 | `home/dev/nvim.nix` | 新增、删除或固定插件及 Treesitter 解析器时 |

---

## 常用工作流

### 编辑 Nix 配置

```
<leader>e    → 打开文件树，在仓库里浏览
<leader>ff   → 搜索 nix 文件名
<leader>fg   → 全文搜索配置项关键词
gcc          → 注释/取消注释配置行
]c / [c      → 浏览 Git 改动
<leader>hs   → 暂存当前改动
# 保存时 stylua 自动格式化 .lua 文件
```

### 阅读 Markdown

```
<leader>ff   → 打开 .md 文件，markview 自动渲染
<leader>tC   → 打开主题浏览器，挑配色
;q           → 退出
```

### 写代码

```
# LSP 自动激活
gd           → 跳到定义
<leader>rn   → 重命名
# 补全自动弹出，Tab 选择确认
```

---

## 插件管理

插件由 Home Manager 的 `programs.neovim.plugins` 管理，不使用 `lazy.nvim`，启动时也不会联网安装或更新插件。

| 位置/命令 | 功能 |
|------|------|
| `home/dev/nvim.nix` | 声明插件、Treesitter 解析器和额外工具 |
| `home/dev/nvim/init.lua` | 配置插件行为、启动页、快捷键和主题 |

修改插件声明或 Lua 配置后，在仓库目录先做结构检查：

```bash
nix-instantiate --parse home/dev/nvim.nix
nixos-rebuild dry-build --flake .
```

确认无误后由用户手动应用：

```bash
sudo nixos-rebuild switch --flake .
```

---

## 故障排查

### 补全不工作

`:LspInfo` — 检查 LSP 是否运行。未启动则确认对应服务器已加入 `home/dev/nvim.nix` 的
`extraPackages`，并在 `init.lua` 中用 `vim.lsp.enable` 启用。

### 插件报错

先运行上面的 `nixos-rebuild dry-build`，确认插件已在 `home/dev/nvim.nix` 声明并已应用对应 generation；不要使用已经移除的 `:Lazy sync`。

### 启动报错

```bash
nvim --headless -c 'qa!' 2>&1 | head -20
```

### 配置被覆盖

Nix rebuild 会重新生成 `~/.config/nvim/init.lua`。永久修改应编辑 `~/myNixOSConfig/home/dev/nvim/init.lua`，然后按[插件管理](#插件管理)中的流程检查并应用。

## 相关链接

- [Yazi 文件管理器](yazi.md) — smart-enter 用 Neovim 打开文本文件
- [Shell 环境](../desktop/shell.md) — 终端编辑器的 alias 环境
- [wiki 首页](../README.md)
