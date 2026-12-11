-- Custom fixed-dark Matugen colorscheme for transparent Foot terminal.
-- Reads ~/.cache/matugen/nvim-colors.lua (dark-only palette published by
-- theme-apply / kos-colors) and keeps foregrounds bright to avoid dark text
-- over translucent dark backgrounds.

vim.cmd("highlight clear")
if vim.fn.exists("syntax_on") == 1 then
  vim.cmd("syntax reset")
end

vim.o.termguicolors = true
vim.o.background = "dark"
vim.g.colors_name = "matugen"

local palette_path = vim.fn.expand("~/.cache/matugen/nvim-colors.lua")
local ok, loaded = pcall(dofile, palette_path)
local raw = ok and type(loaded) == "table" and loaded or {}

local function pick(name, fallback)
  return raw[name] or fallback
end

-- Dark-mode palette: every text/UI foreground uses bright tone-80/90 colors
-- or medium-bright outline; dark surfaces are strictly reserved for containers.
local c = {
  bg = "NONE",
  surface = pick("surface", "#101418"),
  surface_container = pick("surface_container", "#1c2024"),
  selection = pick("secondary_container", "#314b66"),
  fg = pick("on_surface", "#e0e2e9"),
  fg_muted = pick("on_surface_variant", "#c2c7cf"),
  outline = pick("outline", "#8a919c"),
  primary = pick("primary", "#9bcbff"),
  primary_bright = pick("on_primary_container", "#d0e4ff"),
  on_primary = pick("on_primary", "#003256"),
  secondary = pick("secondary", "#aec9e9"),
  secondary_bright = pick("on_secondary_container", "#cbe6ff"),
  tertiary = pick("tertiary", "#eeb0ff"),
  error = pick("error", "#ffb4ab"),
  -- Bright semantic accents kept distinct from wallpaper hue shifts.
  green = "#a6e3a1",
  yellow = "#f9e2af",
  orange = "#fab387",
  cyan = "#89dceb",
  teal = "#94e2d5",
  diff_add_bg = "#1b3326",
  diff_change_bg = "#1e2e42",
  diff_delete_bg = "#3b1d24",
  diff_text_bg = "#2a4361",
}

local function hi(group, opts)
  vim.api.nvim_set_hl(0, group, opts)
end

-- ===== Core UI (transparent over Foot dark blur) =====
hi("Normal", { fg = c.fg, bg = c.bg })
hi("NormalNC", { fg = c.fg, bg = c.bg })
hi("NormalFloat", { fg = c.fg, bg = c.bg })
hi("FloatBorder", { fg = c.outline, bg = c.bg })
hi("FloatTitle", { fg = c.primary, bg = c.bg, bold = true })
hi("FloatFooter", { fg = c.fg_muted, bg = c.bg })
hi("WinSeparator", { fg = c.outline, bg = c.bg })
hi("SignColumn", { fg = c.outline, bg = c.bg })
hi("FoldColumn", { fg = c.outline, bg = c.bg })
hi("Folded", { fg = c.fg_muted, bg = c.surface_container })
hi("LineNr", { fg = c.outline, bg = c.bg })
hi("LineNrAbove", { fg = c.outline, bg = c.bg })
hi("LineNrBelow", { fg = c.outline, bg = c.bg })
hi("CursorLine", { bg = c.surface_container })
hi("CursorLineNr", { fg = c.primary, bg = c.bg, bold = true })
hi("CursorColumn", { bg = c.surface_container })
hi("ColorColumn", { bg = c.surface_container })
hi("EndOfBuffer", { fg = c.outline, bg = c.bg })
hi("NonText", { fg = c.outline })
hi("Whitespace", { fg = c.outline })
hi("SpecialKey", { fg = c.outline })
hi("Conceal", { fg = c.fg_muted })
hi("MsgArea", { fg = c.fg, bg = c.bg })
hi("ModeMsg", { fg = c.primary, bold = true })
hi("MoreMsg", { fg = c.green, bold = true })
hi("Question", { fg = c.primary, bold = true })
hi("WarningMsg", { fg = c.yellow, bold = true })
hi("ErrorMsg", { fg = c.error, bold = true })
hi("StatusLine", { fg = c.fg, bg = c.bg })
hi("StatusLineNC", { fg = c.fg_muted, bg = c.bg })
hi("TabLine", { fg = c.fg_muted, bg = c.bg })
hi("TabLineFill", { bg = c.bg })
hi("TabLineSel", { fg = c.on_primary, bg = c.primary, bold = true })
hi("WinBar", { fg = c.fg, bg = c.bg, bold = true })
hi("WinBarNC", { fg = c.fg_muted, bg = c.bg })

-- Selection, Search, Popups (always bright fg on dark tint or dark fg on bright accent)
hi("Visual", { bg = c.selection })
hi("VisualNOS", { bg = c.selection })
hi("Search", { fg = c.secondary_bright, bg = c.selection, bold = true })
hi("IncSearch", { fg = c.on_primary, bg = c.primary, bold = true })
hi("CurSearch", { fg = c.on_primary, bg = c.tertiary, bold = true })
hi("Substitute", { fg = c.on_primary, bg = c.orange, bold = true })
hi("MatchParen", { fg = c.yellow, bg = c.selection, bold = true })
hi("Pmenu", { fg = c.fg, bg = c.surface_container })
hi("PmenuSel", { fg = c.secondary_bright, bg = c.selection, bold = true })
hi("PmenuKind", { fg = c.primary, bg = c.surface_container })
hi("PmenuKindSel", { fg = c.primary_bright, bg = c.selection, bold = true })
hi("PmenuExtra", { fg = c.fg_muted, bg = c.surface_container })
hi("PmenuExtraSel", { fg = c.fg, bg = c.selection })
hi("PmenuSbar", { bg = c.surface_container })
hi("PmenuThumb", { bg = c.outline })
hi("QuickFixLine", { bg = c.selection, bold = true })
hi("Directory", { fg = c.primary, bold = true })
hi("Title", { fg = c.primary, bold = true })
hi("Underlined", { fg = c.cyan, underline = true })
hi("Todo", { fg = c.on_primary, bg = c.yellow, bold = true })

-- Diff
hi("DiffAdd", { bg = c.diff_add_bg })
hi("DiffChange", { bg = c.diff_change_bg })
hi("DiffDelete", { fg = c.error, bg = c.diff_delete_bg })
hi("DiffText", { bg = c.diff_text_bg, bold = true })
hi("Added", { fg = c.green })
hi("Changed", { fg = c.yellow })
hi("Removed", { fg = c.error })

-- ===== Standard Syntax =====
hi("Comment", { fg = c.fg_muted, italic = true })
hi("Constant", { fg = c.orange })
hi("String", { fg = c.green })
hi("Character", { fg = c.green })
hi("Number", { fg = c.orange })
hi("Float", { fg = c.orange })
hi("Boolean", { fg = c.orange, bold = true })
hi("Identifier", { fg = c.fg })
hi("Function", { fg = c.primary })
hi("Statement", { fg = c.tertiary })
hi("Conditional", { fg = c.tertiary, italic = true })
hi("Repeat", { fg = c.tertiary })
hi("Label", { fg = c.secondary })
hi("Operator", { fg = c.cyan })
hi("Keyword", { fg = c.tertiary })
hi("Exception", { fg = c.error })
hi("PreProc", { fg = c.cyan })
hi("Include", { fg = c.tertiary })
hi("Define", { fg = c.tertiary })
hi("Macro", { fg = c.tertiary })
hi("PreCondit", { fg = c.cyan })
hi("Type", { fg = c.yellow })
hi("StorageClass", { fg = c.tertiary })
hi("Structure", { fg = c.yellow })
hi("Typedef", { fg = c.yellow })
hi("Special", { fg = c.cyan })
hi("SpecialChar", { fg = c.orange })
hi("Tag", { fg = c.primary })
hi("Delimiter", { fg = c.fg_muted })
hi("SpecialComment", { fg = c.fg_muted, italic = true, bold = true })
hi("Debug", { fg = c.error })
hi("Error", { fg = c.error, bold = true })

-- ===== Treesitter =====
hi("@comment", { link = "Comment" })
hi("@comment.documentation", { fg = c.fg_muted, italic = true })
hi("@comment.todo", { fg = c.on_primary, bg = c.yellow, bold = true })
hi("@comment.note", { fg = c.on_primary, bg = c.cyan, bold = true })
hi("@comment.warning", { fg = c.on_primary, bg = c.orange, bold = true })
hi("@comment.error", { fg = c.on_primary, bg = c.error, bold = true })
hi("@variable", { fg = c.fg })
hi("@variable.builtin", { fg = c.error, italic = true })
hi("@variable.parameter", { fg = c.primary_bright })
hi("@variable.member", { fg = c.secondary })
hi("@constant", { fg = c.orange })
hi("@constant.builtin", { fg = c.orange, bold = true })
hi("@constant.macro", { fg = c.cyan })
hi("@module", { fg = c.secondary })
hi("@label", { fg = c.secondary })
hi("@string", { fg = c.green })
hi("@string.documentation", { fg = c.fg_muted })
hi("@string.regexp", { fg = c.orange })
hi("@string.escape", { fg = c.cyan, bold = true })
hi("@string.special.url", { fg = c.cyan, underline = true })
hi("@character", { fg = c.green })
hi("@number", { fg = c.orange })
hi("@number.float", { fg = c.orange })
hi("@boolean", { fg = c.orange, bold = true })
hi("@type", { fg = c.yellow })
hi("@type.builtin", { fg = c.yellow, italic = true })
hi("@type.definition", { fg = c.yellow, bold = true })
hi("@attribute", { fg = c.cyan })
hi("@property", { fg = c.secondary })
hi("@function", { fg = c.primary })
hi("@function.builtin", { fg = c.cyan })
hi("@function.call", { fg = c.primary })
hi("@function.macro", { fg = c.cyan })
hi("@function.method", { fg = c.primary })
hi("@function.method.call", { fg = c.primary })
hi("@constructor", { fg = c.yellow })
hi("@operator", { fg = c.cyan })
hi("@keyword", { fg = c.tertiary })
hi("@keyword.function", { fg = c.tertiary })
hi("@keyword.operator", { fg = c.tertiary })
hi("@keyword.return", { fg = c.tertiary, italic = true })
hi("@keyword.conditional", { fg = c.tertiary })
hi("@keyword.repeat", { fg = c.tertiary })
hi("@keyword.import", { fg = c.cyan })
hi("@punctuation.delimiter", { fg = c.fg_muted })
hi("@punctuation.bracket", { fg = c.secondary_bright })
hi("@punctuation.special", { fg = c.cyan })
hi("@tag", { fg = c.primary })
hi("@tag.attribute", { fg = c.secondary })
hi("@tag.delimiter", { fg = c.fg_muted })
hi("@markup.heading", { fg = c.primary, bold = true })
hi("@markup.heading.1", { fg = c.primary, bold = true })
hi("@markup.heading.2", { fg = c.secondary, bold = true })
hi("@markup.heading.3", { fg = c.tertiary, bold = true })
hi("@markup.heading.4", { fg = c.cyan, bold = true })
hi("@markup.heading.5", { fg = c.green, bold = true })
hi("@markup.heading.6", { fg = c.yellow, bold = true })
hi("@markup.strong", { fg = c.fg, bold = true })
hi("@markup.italic", { fg = c.fg, italic = true })
hi("@markup.strikethrough", { fg = c.fg_muted, strikethrough = true })
hi("@markup.raw", { fg = c.green })
hi("@markup.link", { fg = c.primary })
hi("@markup.link.label", { fg = c.secondary_bright })
hi("@markup.link.url", { fg = c.cyan, underline = true })
hi("@markup.list", { fg = c.tertiary })
hi("@markup.quote", { fg = c.fg_muted, italic = true })

-- LSP semantic token links
hi("@lsp.type.comment", { link = "@comment" })
hi("@lsp.type.property", { link = "@property" })
hi("@lsp.type.variable", { link = "@variable" })
hi("@lsp.type.parameter", { link = "@variable.parameter" })
hi("@lsp.type.function", { link = "@function" })
hi("@lsp.type.method", { link = "@function.method" })
hi("@lsp.type.keyword", { link = "@keyword" })
hi("@lsp.type.type", { link = "@type" })
hi("@lsp.type.namespace", { link = "@module" })

-- ===== Diagnostics & LSP =====
hi("DiagnosticError", { fg = c.error })
hi("DiagnosticWarn", { fg = c.yellow })
hi("DiagnosticInfo", { fg = c.cyan })
hi("DiagnosticHint", { fg = c.teal })
hi("DiagnosticOk", { fg = c.green })
hi("DiagnosticVirtualTextError", { fg = c.error, bg = c.bg })
hi("DiagnosticVirtualTextWarn", { fg = c.yellow, bg = c.bg })
hi("DiagnosticVirtualTextInfo", { fg = c.cyan, bg = c.bg })
hi("DiagnosticVirtualTextHint", { fg = c.teal, bg = c.bg })
hi("DiagnosticUnderlineError", { undercurl = true, sp = c.error })
hi("DiagnosticUnderlineWarn", { undercurl = true, sp = c.yellow })
hi("DiagnosticUnderlineInfo", { undercurl = true, sp = c.cyan })
hi("DiagnosticUnderlineHint", { undercurl = true, sp = c.teal })
hi("LspReferenceText", { bg = c.selection })
hi("LspReferenceRead", { bg = c.selection })
hi("LspReferenceWrite", { bg = c.selection, bold = true })
hi("LspSignatureActiveParameter", { fg = c.primary, bold = true, underline = true })
hi("LspInlayHint", { fg = c.fg_muted, bg = c.bg, italic = true })

-- ===== Plugins =====
-- Snacks
hi("SnacksDashboardNormal", { fg = c.fg, bg = c.bg })
hi("SnacksDashboardNormalNC", { fg = c.fg, bg = c.bg })
hi("SnacksDashboardHeader", { fg = c.primary, bg = c.bg, bold = true })
hi("SnacksDashboardIcon", { fg = c.primary, bg = c.bg, bold = true })
hi("SnacksDashboardDesc", { fg = c.fg, bg = c.bg, bold = true })
hi("SnacksDashboardKey", { fg = c.secondary, bg = c.bg, bold = true })
hi("SnacksDashboardFooter", { fg = c.tertiary, bg = c.bg, bold = true })
hi("SnacksPickerNormal", { fg = c.fg, bg = c.bg })
hi("SnacksPickerBorder", { fg = c.outline, bg = c.bg })
hi("SnacksPickerTitle", { fg = c.primary, bg = c.bg, bold = true })
hi("SnacksPickerMatch", { fg = c.primary, bold = true })
hi("SnacksPickerDir", { fg = c.fg_muted })
hi("SnacksPickerPathHidden", { fg = c.outline })
hi("SnacksPickerPrompt", { fg = c.primary, bold = true })
hi("SnacksNotifierInfo", { fg = c.cyan, bg = c.bg })
hi("SnacksNotifierWarn", { fg = c.yellow, bg = c.bg })
hi("SnacksNotifierError", { fg = c.error, bg = c.bg })
hi("SnacksNotifierBorderInfo", { fg = c.cyan, bg = c.bg })
hi("SnacksNotifierBorderWarn", { fg = c.yellow, bg = c.bg })
hi("SnacksNotifierBorderError", { fg = c.error, bg = c.bg })
hi("SnacksWords", { bg = c.selection })

-- NvimTree
hi("NvimTreeNormal", { fg = c.fg, bg = c.bg })
hi("NvimTreeNormalNC", { fg = c.fg, bg = c.bg })
hi("NvimTreeEndOfBuffer", { fg = c.outline, bg = c.bg })
hi("NvimTreeRootFolder", { fg = c.primary, bold = true })
hi("NvimTreeFolderName", { fg = c.secondary })
hi("NvimTreeOpenedFolderName", { fg = c.primary, bold = true })
hi("NvimTreeFolderIcon", { fg = c.primary })
hi("NvimTreeGitDirty", { fg = c.yellow })
hi("NvimTreeGitNew", { fg = c.green })
hi("NvimTreeGitDeleted", { fg = c.error })
hi("NvimTreeGitIgnored", { fg = c.outline })
hi("NvimTreeIndentMarker", { fg = c.outline })

-- GitSigns
hi("GitSignsAdd", { fg = c.green, bg = c.bg })
hi("GitSignsChange", { fg = c.yellow, bg = c.bg })
hi("GitSignsDelete", { fg = c.error, bg = c.bg })

-- Indent Blankline
hi("IblIndent", { fg = c.outline })
hi("IblScope", { fg = c.primary })

-- WhichKey
hi("WhichKey", { fg = c.primary, bold = true })
hi("WhichKeyGroup", { fg = c.tertiary, bold = true })
hi("WhichKeyDesc", { fg = c.fg })
hi("WhichKeySeparator", { fg = c.outline })
hi("WhichKeyNormal", { fg = c.fg, bg = c.bg })
hi("WhichKeyBorder", { fg = c.outline, bg = c.bg })

-- nvim-cmp
hi("CmpItemAbbr", { fg = c.fg })
hi("CmpItemAbbrDeprecated", { fg = c.fg_muted, strikethrough = true })
hi("CmpItemAbbrMatch", { fg = c.primary, bold = true })
hi("CmpItemAbbrMatchFuzzy", { fg = c.primary, bold = true })
hi("CmpItemMenu", { fg = c.fg_muted })
hi("CmpItemKindFunction", { fg = c.primary })
hi("CmpItemKindMethod", { fg = c.primary })
hi("CmpItemKindKeyword", { fg = c.tertiary })
hi("CmpItemKindVariable", { fg = c.fg })
hi("CmpItemKindField", { fg = c.secondary })
hi("CmpItemKindProperty", { fg = c.secondary })
hi("CmpItemKindClass", { fg = c.yellow })
hi("CmpItemKindStruct", { fg = c.yellow })
hi("CmpItemKindInterface", { fg = c.yellow })
hi("CmpItemKindModule", { fg = c.secondary })
hi("CmpItemKindSnippet", { fg = c.green })
hi("CmpItemKindText", { fg = c.fg_muted })
hi("CmpItemKindFile", { fg = c.cyan })
hi("CmpItemKindFolder", { fg = c.primary })

-- Markview
hi("MarkviewHeading1", { fg = c.primary, bold = true })
hi("MarkviewHeading2", { fg = c.secondary, bold = true })
hi("MarkviewHeading3", { fg = c.tertiary, bold = true })
hi("MarkviewHeading4", { fg = c.cyan, bold = true })
hi("MarkviewHeading5", { fg = c.green, bold = true })
hi("MarkviewHeading6", { fg = c.yellow, bold = true })
hi("MarkviewCode", { bg = c.surface_container })
hi("MarkviewInlineCode", { fg = c.primary_bright, bg = c.surface_container })
hi("MarkviewBlockQuoteDefault", { fg = c.fg_muted, italic = true })
