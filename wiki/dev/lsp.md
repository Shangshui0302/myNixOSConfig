---
title: pi LSP 工具
category: 开发与工具
tags: [lsp, pi, ide, diagnostics]
updated: 2026-11-23
---

# pi LSP 工具（只读）

`~/.pi/agent/extensions/lsp.ts` 把语言服务器接进 pi 会话，提供诊断、定义、引用、
hover 四类只读查询。定位与 DSH-Code 的 LSP 工具一致，刻意不做 rename / format。

## 工具

| 工具 | 参数 | 用途 |
|---|---|---|
| `lsp_diagnostics` | `path`, `waitMs?` | 编译 / 类型 / 语法诊断，最多列 100 条 |
| `lsp_definition` | `path`, `line`, `column?` | 跳到符号定义（支持 LocationLink） |
| `lsp_references` | `path`, `line`, `column?`, `includeDeclaration?` | 枚举真实引用，默认含声明 |
| `lsp_hover` | `path`, `line`, `column?` | 类型签名与文档 |

位置都是 1-based。`column` 省略时取该行第一个非空白字符，覆盖“只知道行号”的用法。

## 服务器矩阵

| 语言 | 服务器 | 启动参数 | 根标记 |
|---|---|---|---|
| Nix | `nixd` | — | `flake.nix`, `.git` |
| Python | `pyright-langserver` | `--stdio` | `pyproject.toml`, `setup.py`, `setup.cfg`, `requirements.txt`, `.git` |
| TS/JS | `typescript-language-server` | `--stdio` | `tsconfig.json`, `jsconfig.json`, `package.json`, `.git` |
| Rust | `rust-analyzer` | — | `Cargo.toml`（需要 `cargo`） |
| Go | `gopls` | — | `go.mod`, `go.work`, `.git`（需要 `go`） |
| C / C++ | `clangd` | — | `compile_commands.json`, `.clangd`, `CMakeLists.txt`, `Makefile`, `.git` |
| Lua | `lua-language-server` | — | `.luarc.json`, `.git` |
| Bash | `bash-language-server` | `start` | `.git` |
| YAML | `yaml-language-server` | `--stdio` | `.git` |
| JSON | `vscode-json-language-server` | `--stdio` | `package.json`, `tsconfig.json`, `.git` |

`cargo`、`rustc`、`go` 随 `home/dev/tools.nix` 一起安装，rust-analyzer 与 gopls
可以直接工作；缺工具链时扩展会立即报错并点名缺哪个二进制，而不是空等 30 秒。

## 行为

- **懒启动**：第一次调用时按 `(server, project root)` 拉起进程，同一 root 复用；
  每个 root 一个实例。
- **根目录**：从文件所在目录向上找标记，找不到就用文件目录。
- **诊断等待**：非空结果在最后一次 `publishDiagnostics` 后留 300ms 静默期再返回，
  避免语言服务器重发旧版本抢占；空结果按语言静默窗口（nix 1.5s、py/ts 1.2s、
  rust 6s），硬上限 10–30s。
- **内容同步**：每次调用重读文件；内容变了发 `didChange`，没变直接命中缓存。
  因此“改坏 → 查诊断 → 改好 → 再查”会返回新的结果。
- **自动诊断**：`edit` / `write` 成功后，扩展会给工具结果追加一段 `[LSP]` 摘要
  （最多 15 条，4s 预算）；无诊断、非代码文件、失败的编辑都不追加。
- **退出**：`session_shutdown` 里逐个 `shutdown` → `exit`，150ms 后按进程组
  `SIGKILL`，`nixd-attrset-eval` 这类子进程也会被一起清掉。

## 配套小体验

三个同样是用户级扩展（`~/.pi/agent/extensions/`）：

- `status-lsp.ts`：footer 显示最近一次 LSP 检查结果，`LSP …` / `LSP ok` / `LSP 3`。
- `todo.ts`：`todo` 工具；`/todos` 开关输入栏上方的常驻列表（开关状态跨 reload 保留），footer 同时显示 `todos 2/5` 进度。
- `notify.ts`：TUI 里 run 结束后发 OSC 777 “Ready for input” 通知，print 模式静默。

## 已知限制

- 只读：没有 rename、format、code action、workspace symbol。
- 每个 root 一个实例；monorepo 的多个子项目会各起一个。
- 大项目首次索引慢，rust-analyzer 的上限是 30s；自动诊断只等 4s，冷启动时可能
  只拿到空结果，需要显式再调一次 `lsp_diagnostics`。
- 扩展是用户级文件（`~/.pi/agent/extensions/lsp.ts`），暂不纳入 Home Manager：
  pi 配置还在快速变动期，避免改一次扩展就重建系统。

## 验证

```bash
# 语言矩阵（交互式会话里）
/lsp-servers

# 真实错误：python
pi --print "调用 lsp_diagnostics，path=/tmp/lsp-test/app.py"

# 跳定义 / 引用 / hover
pi --print "调用 lsp_definition，path=/tmp/lsp-test/ts/c.ts，line=5"

# 自动诊断：让 pi 改一个坏文件，工具结果尾部应出现 [LSP] 摘要
```

确定性回归用 `/tmp/lsp-test/run.mjs`：直接 import 扩展、桩掉 pi API、按语言跑
`lsp_diagnostics` / `lsp_definition` / `lsp_references` / `lsp_hover`，不经过模型。
