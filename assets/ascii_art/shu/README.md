# 黍（Shu）字符画素材

基于原图重新按 Foot 所用 Iosevka 字形真实纵横比（`2.5:1`，`hhea=1250 / advance=500`）校准生成的五份字符画，并去除原图左上角水印。文件名前缀 `shu-` 指角色黍。

| 文件 | 尺寸 | 格式 | 用途 |
|---|---|---|---|
| `shu-halo-halfblock-22h.txt` | 22×44 | 24 位真彩 ANSI（半块主体 + 盲文光环） | **Neovim dashboard 在用**，由 `home/dev/nvim.nix` 装到 `~/.config/nvim/art/`，配合 `height = 23, width = 44, indent = 10` 在 64 列面板中居中 |
| `shu-halo-halfblock-24h.txt` | 24×48 | 24 位真彩 ANSI（半块主体 + 盲文光环） | 备选，更高（`height = 25, width = 48, indent = 8`） |
| `shu-halo-braille-color-22h.txt` | 22×44 | 24 位真彩 ANSI（仅前景色盲文） | 备选，背景全透明，可透出 Foot 毛玻璃（`height = 23, width = 44, indent = 10`） |
| `shu-halo-braille-20h.txt` | 20×40 | 纯 UTF-8 盲文线稿、单色 | 备选，可直接进 `header` 段（无 ANSI） |
| `shu-halo-braille-16h.txt` | 16×32 | 纯 UTF-8 盲文线稿、单色 | 备选，矮窗口用 |

## 渲染注意

这些画是带内部缩进的整块图形，行宽不等。渲染时必须用 `indent = math.floor((64 - width) / 2)` **整块统一左偏移居中**；用逐行居中（Snacks 的 `align="center"`）会让每行位移不同，画面歪斜、光环压扁。

换成别的图时，改 `home/dev/nvim/init.lua` 里 dashboard 那段 `cmd`、`height`、`width` 和 `indent`（同时同步 `home/dev/nvim.nix` 中的安装文件名）；命令串变了会换 Snacks 缓存键，自动重新渲染。
