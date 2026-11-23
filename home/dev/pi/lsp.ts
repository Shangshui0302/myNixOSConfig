// Read-only LSP client: diagnostics, definition, references, hover.
// One language server per (server, project root), started lazily and killed on session shutdown.
import { spawn, spawnSync, type ChildProcess } from "node:child_process"
import { existsSync, readFileSync, statSync } from "node:fs"
import { basename, dirname, extname, join, relative, resolve } from "node:path"
import { fileURLToPath, pathToFileURL } from "node:url"
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent"

type Position = { line: number; character: number }
type Range = { start: Position; end: Position }
type Diagnostic = {
  range: Range
  severity?: number
  source?: string
  message: string
  code?: string | number
}
type Location = { uri: string; range: Range }

type LangSpec = {
  id: string
  server: string
  args: string[]
  exts: string[]
  languageId: (file: string) => string
  markers: string[]
  /** Binaries that must be on PATH for the server to work. */
  requires?: string[]
  /** Quiet time after an empty publish before giving up. */
  emptySettleMs: number
  /** Hard cap for a diagnostics wait. */
  maxWaitMs: number
}

const LANGS: LangSpec[] = [
  {
    id: "nix",
    server: "nixd",
    args: [],
    exts: [".nix"],
    languageId: () => "nix",
    markers: ["flake.nix", ".git"],
    emptySettleMs: 1500,
    maxWaitMs: 10000,
  },
  {
    id: "python",
    server: "pyright-langserver",
    args: ["--stdio"],
    exts: [".py", ".pyi"],
    languageId: () => "python",
    markers: ["pyproject.toml", "setup.py", "setup.cfg", "requirements.txt", ".git"],
    emptySettleMs: 1200,
    maxWaitMs: 8000,
  },
  {
    id: "typescript",
    server: "typescript-language-server",
    args: ["--stdio"],
    exts: [".ts", ".tsx", ".mts", ".cts", ".js", ".jsx", ".mjs", ".cjs"],
    languageId: (file) => {
      const ext = extname(file)
      if (ext === ".tsx") return "typescriptreact"
      if (ext === ".jsx") return "javascriptreact"
      if (ext === ".js" || ext === ".mjs" || ext === ".cjs") return "javascript"
      return "typescript"
    },
    markers: ["tsconfig.json", "jsconfig.json", "package.json", ".git"],
    emptySettleMs: 1200,
    maxWaitMs: 8000,
  },
  {
    id: "rust",
    server: "rust-analyzer",
    args: [],
    exts: [".rs"],
    languageId: () => "rust",
    markers: ["Cargo.toml"],
    requires: ["cargo"],
    emptySettleMs: 6000,
    maxWaitMs: 30000,
  },
  {
    id: "go",
    server: "gopls",
    args: [],
    exts: [".go"],
    languageId: () => "go",
    markers: ["go.mod", "go.work", ".git"],
    requires: ["go"],
    emptySettleMs: 2500,
    maxWaitMs: 12000,
  },
  {
    id: "c",
    server: "clangd",
    args: [],
    exts: [".c", ".h"],
    languageId: () => "c",
    markers: ["compile_commands.json", ".clangd", "CMakeLists.txt", "Makefile", ".git"],
    emptySettleMs: 1800,
    maxWaitMs: 10000,
  },
  {
    id: "cpp",
    server: "clangd",
    args: [],
    exts: [".cc", ".cpp", ".cxx", ".hpp", ".hh", ".hxx"],
    languageId: () => "cpp",
    markers: ["compile_commands.json", ".clangd", "CMakeLists.txt", "Makefile", ".git"],
    emptySettleMs: 1800,
    maxWaitMs: 10000,
  },
  {
    id: "lua",
    server: "lua-language-server",
    args: [],
    exts: [".lua"],
    languageId: () => "lua",
    markers: [".luarc.json", ".git"],
    emptySettleMs: 1500,
    maxWaitMs: 8000,
  },
  {
    id: "bash",
    server: "bash-language-server",
    args: ["start"],
    exts: [".sh", ".bash"],
    languageId: () => "shellscript",
    markers: [".git"],
    emptySettleMs: 1000,
    maxWaitMs: 5000,
  },
  {
    id: "yaml",
    server: "yaml-language-server",
    args: ["--stdio"],
    exts: [".yaml", ".yml"],
    languageId: () => "yaml",
    markers: [".git"],
    emptySettleMs: 1000,
    maxWaitMs: 5000,
  },
  {
    id: "json",
    server: "vscode-json-language-server",
    args: ["--stdio"],
    exts: [".json", ".jsonc"],
    languageId: () => "json",
    markers: ["package.json", "tsconfig.json", ".git"],
    emptySettleMs: 1000,
    maxWaitMs: 5000,
  },
]

function langForFile(file: string): LangSpec | undefined {
  const ext = extname(file).toLowerCase()
  return LANGS.find((lang) => lang.exts.includes(ext))
}

function findRoot(file: string, markers: string[]): string {
  let dir = dirname(resolve(file))
  for (;;) {
    for (const marker of markers) {
      if (existsSync(join(dir, marker))) return dir
    }
    const parent = dirname(dir)
    if (parent === dir) return dirname(resolve(file))
    dir = parent
  }
}

function displayPath(file: string, cwd: string): string {
  const rel = relative(cwd, file)
  return rel && !rel.startsWith("..") ? rel : file
}

function lineText(file: string, line0: number): string {
  try {
    const lines = readFileSync(file, "utf8").split("\n")
    return (lines[line0] ?? "").trim()
  } catch {
    return ""
  }
}

function severityName(severity: number | undefined): string {
  switch (severity) {
    case 1:
      return "error"
    case 2:
      return "warning"
    case 3:
      return "info"
    case 4:
      return "hint"
    default:
      return "diagnostic"
  }
}

type Pending = {
  resolve: (value: unknown) => void
  reject: (error: Error) => void
  timer: NodeJS.Timeout
  method: string
}

class LspClient {
  spec: LangSpec
  root: string
  proc: ChildProcess | undefined
  private buf: Buffer = Buffer.alloc(0)
  private nextId = 1
  private pending = new Map<number, Pending>()
  private docs = new Map<string, { version: number; text: string }>()
  private diags = new Map<string, { version: number; items: Diagnostic[] }>()
  private waiters = new Map<string, Array<(items: Diagnostic[]) => void>>()
  private timers = new Map<string, NodeJS.Timeout>()
  private log: string[] = []
  private stopped = false

  constructor(spec: LangSpec, root: string) {
    this.spec = spec
    this.root = root
  }

  async start(): Promise<void> {
    const proc = spawn(this.spec.server, this.spec.args, {
      cwd: this.root,
      stdio: ["pipe", "pipe", "pipe"],
      env: process.env,
      detached: true,
    })
    this.proc = proc
    proc.on("error", (error) => {
      this.failAll(
        new Error(
          `Failed to start ${this.spec.server}: ${error.message}. Is it installed and on PATH?`,
        ),
      )
    })
    proc.on("exit", (code, signal) => {
      if (this.stopped) return
      this.failAll(
        new Error(
          `${this.spec.server} exited (code ${code ?? "null"}, signal ${signal ?? "none"}). ${this.tailLog()}`,
        ),
      )
    })
    proc.stderr?.on("data", (chunk: Buffer) => {
      this.log.push(chunk.toString())
      if (this.log.length > 50) this.log.shift()
    })
    proc.stdout?.on("data", (chunk: Buffer) => this.onData(chunk))

    const rootUri = pathToFileURL(this.root).href
    await this.request(
      "initialize",
      {
        processId: process.pid,
        clientInfo: { name: "pi-lsp", version: "1.0.0" },
        rootPath: this.root,
        rootUri,
        workspaceFolders: [{ uri: rootUri, name: basename(this.root) }],
        capabilities: {
          textDocument: {
            synchronization: { dynamicRegistration: false, willSave: false, didSave: false },
            definition: { linkSupport: true },
            references: {},
            hover: { contentFormat: ["markdown", "plaintext"] },
            publishDiagnostics: { relatedInformation: true, versionSupport: true },
          },
          workspace: {
            workspaceFolders: true,
            configuration: true,
            didChangeConfiguration: { dynamicRegistration: false },
          },
          window: { workDoneProgress: true },
        },
      },
      20000,
    )
    this.notify("initialized", {})
  }

  docCount(): number {
    return this.docs.size
  }

  private tailLog(): string {
    const text = this.log.join("").trim()
    return text ? `stderr: ${text.slice(-800)}` : ""
  }

  private onData(chunk: Buffer): void {
    this.buf = Buffer.concat([this.buf, chunk])
    for (;;) {
      const headerEnd = this.buf.indexOf("\r\n\r\n")
      if (headerEnd < 0) return
      const header = this.buf.subarray(0, headerEnd).toString("ascii")
      const match = /Content-Length:\s*(\d+)/i.exec(header)
      if (!match) {
        this.buf = this.buf.subarray(headerEnd + 4)
        continue
      }
      const length = Number(match[1])
      const start = headerEnd + 4
      if (this.buf.length < start + length) return
      const body = this.buf.subarray(start, start + length).toString("utf8")
      this.buf = this.buf.subarray(start + length)
      let message: any
      try {
        message = JSON.parse(body)
      } catch {
        continue
      }
      this.handleMessage(message)
    }
  }

  private handleMessage(message: any): void {
    if (typeof message.id === "number" && message.method) {
      this.handleServerRequest(message)
      return
    }
    if (typeof message.id === "number" && ("result" in message || "error" in message)) {
      const pending = this.pending.get(message.id)
      if (!pending) return
      this.pending.delete(message.id)
      clearTimeout(pending.timer)
      if (message.error) {
        pending.reject(
          new Error(
            `${pending.method} failed: ${message.error.message ?? JSON.stringify(message.error)}`,
          ),
        )
      } else {
        pending.resolve(message.result)
      }
      return
    }
    if (message.method === "textDocument/publishDiagnostics") {
      this.onDiagnostics(message.params)
      return
    }
    if (message.method === "window/showMessage") {
      this.log.push(`showMessage: ${message.params?.message ?? ""}`)
      return
    }
    if (message.method === "window/logMessage") {
      this.log.push(message.params?.message ?? "")
      if (this.log.length > 50) this.log.shift()
    }
  }

  private handleServerRequest(message: any): void {
    let result: unknown = null
    if (message.method === "workspace/configuration") {
      const count = Array.isArray(message.params?.items) ? message.params.items.length : 0
      result = Array.from({ length: count }, () => ({}))
    } else if (message.method === "workspace/workspaceFolders") {
      result = [{ uri: pathToFileURL(this.root).href, name: basename(this.root) }]
    } else if (message.method === "window/showMessageRequest") {
      result = null
    }
    this.write({ jsonrpc: "2.0", id: message.id, result })
  }

  private onDiagnostics(params: any): void {
    const uri = String(params?.uri ?? "")
    if (!uri) return
    const items = Array.isArray(params.diagnostics) ? (params.diagnostics as Diagnostic[]) : []
    const doc = this.docs.get(uri)
    const version = typeof params.version === "number" ? params.version : (doc?.version ?? 0)
    if (doc && typeof params.version === "number" && params.version < doc.version) return
    this.diags.set(uri, { version, items })
    const waiters = this.waiters.get(uri)
    if (waiters && waiters.length > 0) {
      // Wait for a quiet window so a stale republish (old version) cannot win the race.
      clearTimeout(this.timers.get(uri))
      const delay = items.length > 0 ? 300 : this.spec.emptySettleMs
      const timer = setTimeout(() => {
        const latest = this.diags.get(uri)?.items ?? []
        for (const resolve of (this.waiters.get(uri) ?? []).splice(0)) resolve(latest)
        this.timers.delete(uri)
      }, delay)
      this.timers.set(uri, timer)
    }
  }

  private write(message: unknown): void {
    if (!this.proc?.stdin || this.proc.stdin.destroyed) return
    const body = JSON.stringify(message)
    this.proc.stdin.write(`Content-Length: ${Buffer.byteLength(body)}\r\n\r\n${body}`)
  }

  private notify(method: string, params: unknown): void {
    this.write({ jsonrpc: "2.0", method, params })
  }

  request(method: string, params: unknown, timeoutMs = 10000): Promise<any> {
    if (this.stopped) return Promise.reject(new Error(`${this.spec.server} is shut down`))
    const id = this.nextId++
    return new Promise((resolvePromise, rejectPromise) => {
      const timer = setTimeout(() => {
        this.pending.delete(id)
        rejectPromise(
          new Error(`${method} timed out after ${timeoutMs}ms (${this.spec.server}, ${this.root})`),
        )
      }, timeoutMs)
      this.pending.set(id, { resolve: resolvePromise, reject: rejectPromise, timer, method })
      this.write({ jsonrpc: "2.0", id, method, params })
    })
  }

  ensureOpen(uri: string, text: string): void {
    const doc = this.docs.get(uri)
    if (!doc) {
      this.docs.set(uri, { version: 1, text })
      this.notify("textDocument/didOpen", {
        textDocument: {
          uri,
          languageId: this.spec.languageId(fileURLToPath(uri)),
          version: 1,
          text,
        },
      })
      return
    }
    if (doc.text !== text) {
      doc.version += 1
      doc.text = text
      this.notify("textDocument/didChange", {
        textDocument: { uri, version: doc.version },
        contentChanges: [{ text }],
      })
    }
  }

  /** Returns diagnostics for the current content, waiting for a fresh publish when needed. */
  async diagnosticsFor(
    uri: string,
    text: string,
    extraWaitMs = 0,
    budgetMs?: number,
  ): Promise<Diagnostic[]> {
    const doc = this.docs.get(uri)
    const cached = this.diags.get(uri)
    if (doc && cached && doc.text === text && cached.version === doc.version) return cached.items

    this.diags.delete(uri)
    this.ensureOpen(uri, text)
    const fresh = this.diags.get(uri)
    if (fresh) return fresh.items

    return await new Promise<Diagnostic[]>((resolvePromise) => {
      const deadline = setTimeout(() => {
        this.waiters.set(
          uri,
          (this.waiters.get(uri) ?? []).filter((fn) => fn !== finish),
        )
        clearTimeout(this.timers.get(uri))
        this.timers.delete(uri)
        resolvePromise(this.diags.get(uri)?.items ?? [])
      }, Math.min(this.spec.maxWaitMs + Math.max(0, extraWaitMs), budgetMs ?? Number.POSITIVE_INFINITY))

      const finish = (items: Diagnostic[]): void => {
        clearTimeout(deadline)
        clearTimeout(this.timers.get(uri))
        this.timers.delete(uri)
        resolvePromise(items)
      }
      const list = this.waiters.get(uri) ?? []
      list.push(finish)
      this.waiters.set(uri, list)
    })
  }

  private killTree(): void {
    const pid = this.proc?.pid
    if (!pid) return
    try {
      process.kill(-pid, "SIGKILL")
    } catch {
      try {
        this.proc.kill("SIGKILL")
      } catch {
        // Already gone.
      }
    }
  }

  private failAll(error: Error): void {
    for (const [, pending] of this.pending) {
      clearTimeout(pending.timer)
      pending.reject(error)
    }
    this.pending.clear()
  }

  async stop(): Promise<void> {
    if (this.stopped) return
    for (const timer of this.timers.values()) clearTimeout(timer)
    this.timers.clear()
    try {
      await this.request("shutdown", null, 1000)
      this.notify("exit", null)
    } catch {
      // Server may already be gone.
    }
    await new Promise<void>((resolve) => setTimeout(resolve, 150))
    if (this.proc && this.proc.exitCode === null) this.killTree()
    this.stopped = true
  }
}

const clients = new Map<string, Promise<LspClient>>()

async function getClient(spec: LangSpec, root: string): Promise<LspClient> {
  const key = `${spec.server}|${root}`
  const existing = clients.get(key)
  if (existing) return existing
  const client = new LspClient(spec, root)
  const promise = client
    .start()
    .then(() => client)
    .catch((error: Error) => {
      clients.delete(key)
      throw error
    })
  clients.set(key, promise)
  return promise
}

function unsupported(file: string): Error {
  const ext = extname(file) || "(no extension)"
  return new Error(
    `No language server configured for ${ext}. Supported: ${LANGS.map((l) => `${l.id} [${l.exts.join(" ")}]`).join(", ")}`,
  )
}

async function prepare(file: string, cwd: string): Promise<{
  client: LspClient
  uri: string
  text: string
  root: string
  spec: LangSpec
}> {
  const absolute = resolve(cwd, file.startsWith("@") ? file.slice(1) : file)
  if (!existsSync(absolute)) throw new Error(`File not found: ${absolute}`)
  if (statSync(absolute).isDirectory()) throw new Error(`Not a file: ${absolute}`)
  const spec = langForFile(absolute)
  if (!spec) throw unsupported(absolute)
  for (const binary of spec.requires ?? []) {
    const found = spawnSync("which", [binary], { encoding: "utf8" })
    if (found.status !== 0) {
      throw new Error(
        `${spec.server} needs \`${binary}\` on PATH, but it was not found. Install the toolchain or use a different language.`,
      )
    }
  }
  const root = findRoot(absolute, spec.markers)
  const client = await getClient(spec, root)
  return { client, uri: pathToFileURL(absolute).href, text: readFileSync(absolute, "utf8"), root, spec }
}

async function diagnosticsReport(
  path: string,
  cwd: string,
  extraWaitMs = 0,
  budgetMs?: number,
): Promise<{ items: Diagnostic[]; spec: LangSpec; root: string; file: string }> {
  const { client, uri, text, root, spec } = await prepare(path, cwd)
  const items = await client.diagnosticsFor(uri, text, extraWaitMs, budgetMs)
  return { items, spec, root, file: fileURLToPath(uri) }
}

function formatDiagnostics(
  file: string,
  cwd: string,
  items: Diagnostic[],
  limit = 100,
): string {
  const lines = items.map((diag) => {
    const line = diag.range.start.line + 1
    const col = diag.range.start.character + 1
    const source = diag.source ? ` (${diag.source}${diag.code ? ` ${diag.code}` : ""})` : ""
    return `${displayPath(file, cwd)}:${line}:${col} [${severityName(diag.severity)}] ${diag.message}${source}`
  })
  const shown = lines.slice(0, limit)
  const more = lines.length > limit ? `\n… ${lines.length - limit} more` : ""
  return `${shown.join("\n")}${more}`
}

function clampPosition(line: number, column: number): Position {
  return {
    line: Math.max(0, Math.floor(line) - 1),
    character: Math.max(0, Math.floor(column) - 1),
  }
}

function firstColumn(text: string, line1: number): number {
  const raw = text.split("\n")[Math.max(0, Math.floor(line1) - 1)] ?? ""
  return raw.length - raw.trimStart().length + 1
}

function locationText(loc: Location, cwd: string): string {
  const file = fileURLToPath(loc.uri)
  const line = loc.range.start.line
  const text = lineText(file, line)
  return `${displayPath(file, cwd)}:${line + 1}:${loc.range.start.character + 1}${text ? `  ${text}` : ""}`
}

function normalizeLocations(result: any): Location[] {
  if (!result) return []
  const list = Array.isArray(result) ? result : [result]
  const out: Location[] = []
  for (const item of list) {
    if (!item) continue
    if (item.targetUri) {
      out.push({ uri: item.targetUri, range: item.targetSelectionRange ?? item.targetRange })
    } else if (item.uri && item.range) {
      out.push({ uri: item.uri, range: item.range })
    }
  }
  return out
}

function hoverText(contents: any): string {
  if (!contents) return ""
  if (typeof contents === "string") return contents
  if (Array.isArray(contents)) {
    return contents
      .map((part) => {
        if (typeof part === "string") return part
        if (part?.language) return `\`\`\`${part.language}\n${part.value}\n\`\`\``
        return part?.value ?? ""
      })
      .join("\n\n")
      .trim()
  }
  return contents.value ?? ""
}

export default function (pi: ExtensionAPI): void {
  const specText = LANGS.map(
    (lang) => `${lang.id}: ${lang.server} ${lang.args.join(" ")} (${lang.exts.join(", ")})`,
  ).join("\n")

  pi.registerCommand("lsp-status", {
    description: "List this session's language servers and project roots",
    handler: async (_args, ctx) => {
      const entries = await Promise.all(
        [...clients.entries()].map(async ([key, promise]) => {
          try {
            const client = await promise
            return `${client.spec.server} root=${displayPath(client.root, ctx.cwd)} docs=${client.docCount()}`
          } catch (error) {
            return `${key} failed: ${(error as Error).message}`
          }
        }),
      )
      ctx.ui.notify(entries.length > 0 ? entries.join("\n") : "No language servers started yet", "info")
    },
  })

  pi.registerTool({
    name: "lsp_diagnostics",
    label: "LSP Diagnostics",
    description:
      "Get compiler/type-checker diagnostics for a file from its language server (nix, python, typescript, rust, go, c/c++, lua, bash, yaml, json).",
    promptSnippet: "Get type and compiler diagnostics for a file from a language server",
    promptGuidelines: [
      "Use lsp_diagnostics after editing code to surface type, syntax, and lint errors that plain text search cannot find.",
    ],
    parameters: {
      type: "object",
      properties: {
        path: { type: "string", description: "File path (absolute or relative to cwd)" },
        waitMs: {
          type: "integer",
          minimum: 0,
          description: "Optional extra wait budget in milliseconds for slow servers",
        },
      },
      required: ["path"],
      additionalProperties: false,
    },
    async execute(_toolCallId, params: any, signal: AbortSignal | undefined, _onUpdate, ctx) {
      const { items, root, spec, file } = await diagnosticsReport(
        String(params.path),
        ctx.cwd,
        Number(params.waitMs ?? 0),
      )
      signal?.throwIfAborted()

      const header = items.length === 0 ? "No diagnostics" : `${items.length} diagnostic(s)`
      const footer = `\n\n(${spec.server}, root ${displayPath(root, ctx.cwd)})`

      return {
        content: [
          { type: "text", text: `${header}\n${formatDiagnostics(file, ctx.cwd, items)}${footer}` },
        ],
        details: {
          kind: "diagnostics",
          server: spec.server,
          root,
          file,
          count: items.length,
          diagnostics: items.slice(0, 200).map((diag) => ({
            line: diag.range.start.line + 1,
            column: diag.range.start.character + 1,
            severity: severityName(diag.severity),
            message: diag.message,
            source: diag.source,
            code: diag.code,
          })),
        },
      }
    },
  })

  pi.registerTool({
    name: "lsp_definition",
    label: "LSP Definition",
    description:
      "Jump to the definition(s) of the symbol at a 1-based line/column using the file's language server.",
    promptSnippet: "Find a symbol's definition through its language server",
    promptGuidelines: [
      "Use lsp_definition to locate a symbol's definition precisely instead of guessing with grep.",
    ],
    parameters: {
      type: "object",
      properties: {
        path: { type: "string", description: "File path (absolute or relative to cwd)" },
        line: { type: "integer", minimum: 1, description: "1-based line number" },
        column: { type: "integer", minimum: 1, description: "1-based column (default: first non-space character on the line)" },
      },
      required: ["path", "line"],
      additionalProperties: false,
    },
    async execute(_toolCallId, params: any, signal: AbortSignal | undefined, _onUpdate, ctx) {
      const { client, uri, text, root, spec } = await prepare(String(params.path), ctx.cwd)
      client.ensureOpen(uri, text)
      signal?.throwIfAborted()
      const result = await client.request("textDocument/definition", {
        textDocument: { uri },
        position: clampPosition(
          Number(params.line),
          params.column ? Number(params.column) : firstColumn(text, Number(params.line)),
        ),
      })
      signal?.throwIfAborted()
      const locations = normalizeLocations(result)
      const body =
        locations.length === 0
          ? "No definition found"
          : locations.map((loc) => locationText(loc, ctx.cwd)).join("\n")
      return {
        content: [
          {
            type: "text",
            text: `${body}\n\n(${spec.server}, root ${displayPath(root, ctx.cwd)})`,
          },
        ],
        details: { kind: "definition", server: spec.server, root, locations: locations.length },
      }
    },
  })

  pi.registerTool({
    name: "lsp_references",
    label: "LSP References",
    description: "Find all references to the symbol at a 1-based line/column via its language server.",
    promptSnippet: "Find symbol references through its language server",
    promptGuidelines: [
      "Use lsp_references to enumerate real usages instead of regex search, especially before renaming or deleting an API.",
    ],
    parameters: {
      type: "object",
      properties: {
        path: { type: "string", description: "File path (absolute or relative to cwd)" },
        line: { type: "integer", minimum: 1, description: "1-based line number" },
        column: { type: "integer", minimum: 1, description: "1-based column (default: first non-space character on the line)" },
        includeDeclaration: {
          type: "boolean",
          description: "Include the declaration itself (default true)",
        },
      },
      required: ["path", "line"],
      additionalProperties: false,
    },
    async execute(_toolCallId, params: any, signal: AbortSignal | undefined, _onUpdate, ctx) {
      const { client, uri, text, root, spec } = await prepare(String(params.path), ctx.cwd)
      client.ensureOpen(uri, text)
      signal?.throwIfAborted()
      const result = await client.request("textDocument/references", {
        textDocument: { uri },
        position: clampPosition(
          Number(params.line),
          params.column ? Number(params.column) : firstColumn(text, Number(params.line)),
        ),
        context: { includeDeclaration: params.includeDeclaration !== false },
      })
      signal?.throwIfAborted()
      const locations = normalizeLocations(result)
      const lines = locations.map((loc) => locationText(loc, ctx.cwd))
      const shown = lines.slice(0, 100)
      const more = lines.length > 100 ? `\n… ${lines.length - 100} more` : ""
      return {
        content: [
          {
            type: "text",
            text: `${locations.length} reference(s)\n${shown.join("\n")}${more}\n\n(${spec.server}, root ${displayPath(root, ctx.cwd)})`,
          },
        ],
        details: { kind: "references", server: spec.server, root, count: locations.length },
      }
    },
  })

  pi.registerTool({
    name: "lsp_hover",
    label: "LSP Hover",
    description: "Get the type signature and documentation of the symbol at a 1-based line/column.",
    promptSnippet: "Read a symbol's type signature and docs through its language server",
    promptGuidelines: [
      "Use lsp_hover to learn a symbol's type or docs quickly before editing code around it.",
    ],
    parameters: {
      type: "object",
      properties: {
        path: { type: "string", description: "File path (absolute or relative to cwd)" },
        line: { type: "integer", minimum: 1, description: "1-based line number" },
        column: { type: "integer", minimum: 1, description: "1-based column (default: first non-space character on the line)" },
      },
      required: ["path", "line"],
      additionalProperties: false,
    },
    async execute(_toolCallId, params: any, signal: AbortSignal | undefined, _onUpdate, ctx) {
      const { client, uri, text, root, spec } = await prepare(String(params.path), ctx.cwd)
      client.ensureOpen(uri, text)
      signal?.throwIfAborted()
      const result = await client.request("textDocument/hover", {
        textDocument: { uri },
        position: clampPosition(
          Number(params.line),
          params.column ? Number(params.column) : firstColumn(text, Number(params.line)),
        ),
      })
      signal?.throwIfAborted()
      const text2 = hoverText(result?.contents)
      const body = text2 || "No hover information"
      return {
        content: [
          {
            type: "text",
            text: `${body}\n\n(${spec.server}, root ${displayPath(root, ctx.cwd)})`,
          },
        ],
        details: { kind: "hover", server: spec.server, root },
      }
    },
  })

  // Attach diagnostics to successful edit/write results so errors surface without an extra call.
  pi.on("tool_result", async (event: any, ctx) => {
    if (event.toolName !== "edit" && event.toolName !== "write") return
    if (event.isError) return
    const path = (event.input as { path?: unknown } | undefined)?.path
    if (typeof path !== "string") return
    const absolute = resolve(ctx.cwd, path.startsWith("@") ? path.slice(1) : path)
    if (!langForFile(absolute) || !existsSync(absolute)) return
    try {
      const { items, spec, file } = await diagnosticsReport(absolute, ctx.cwd, 0, 4000)
      if (items.length === 0) return
      const note = `\n\n[LSP] ${items.length} diagnostic(s) from ${spec.server}:\n${formatDiagnostics(file, ctx.cwd, items, 15)}`
      return { content: [...event.content, { type: "text", text: note }] }
    } catch {
      return
    }
  })

  pi.on("session_shutdown", async () => {
    const active = [...clients.values()]
    clients.clear()
    await Promise.allSettled(
      active.map(async (promise) => {
        try {
          const client = await promise
          await client.stop()
        } catch {
          // Failed clients have nothing to stop.
        }
      }),
    )
  })

  pi.registerCommand("lsp-servers", {
    description: "Show the configured language server matrix",
    handler: async (_args, ctx) => {
      ctx.ui.notify(specText, "info")
    },
  })
}
