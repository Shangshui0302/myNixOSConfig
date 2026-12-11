# 黍（Shu）字符画素材

由 Gemini 生成的字符画素材包中挑选保留的五份。文件名前缀 `shu-` 指角色黍。

| 文件 | 尺寸 | 格式 | 用途 |
|---|---|---|---|
| `shu-halo-halfblock-22h.txt` | 22×41 | 24 位真彩 ANSI（含背景色） | **Neovim dashboard 在用**，由 `home/dev/nvim.nix` 装到 `~/.config/nvim/art/` |
| `shu-halo-halfblock-24h.txt` | 24×45 | 24 位真彩 ANSI（含背景色） | 备选，更高 |
| `shu-halo-braille-color-22h.txt` | 22×42 | 24 位真彩 ANSI（仅前景色） | 备选，背景透明，能透出 Foot 毛玻璃 |
| `shu-halo-braille-20h.txt` | 20×38 | 纯 UTF-8 盲文、单色 | 备选，可直接进 `header` 段（无 ANSI） |
| `shu-halo-braille-16h.txt` | 16×35 | 纯 UTF-8 盲文、单色 | 备选，矮窗口用 |

## 渲染注意

这些画是带内部缩进的整块图形，行宽不等（例如 22h 那张每行 31–41 列）。渲染时必须**整块统一左偏移**，或按原样从第 0 列输出；用逐行居中（Snacks 的 `align="center"`）会让每行位移不同，画面歪斜、光环那侧被压扁。

换成别的图时，改 `home/dev/nvim/init.lua` 里 dashboard 那段 `cmd` 和 `height`；命令串变了会换 Snacks 缓存键，自动重新渲染。
