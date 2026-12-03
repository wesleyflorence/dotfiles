-- LSP setup for Neovim 0.11+ / mason-lspconfig v2.
-- mason-lspconfig v2 dropped `handlers`; servers are configured with
-- vim.lsp.config() and auto-enabled by mason-lspconfig once installed.

-- Keymaps on attach (replaces the old on_attach)
vim.api.nvim_create_autocmd("LspAttach", {
  group = vim.api.nvim_create_augroup("user_lsp_attach", { clear = true }),
  callback = function(args)
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    local bufnr = args.buf
    local opts = { buffer = bufnr }

    if client and client:supports_method("textDocument/inlayHint") then
      vim.lsp.inlay_hint.enable(true, { bufnr = bufnr })
    end

    -- Core defaults cover the rest: K hover, grn rename, gra code action,
    -- grr references, gri implementation, grt type def, gO symbols,
    -- <C-s> signature help (insert), [d / ]d diagnostics.
    vim.keymap.set("n", "gd", vim.lsp.buf.definition, opts)
    vim.keymap.set("n", "gD", vim.lsp.buf.declaration, opts)
  end,
})

vim.diagnostic.config({
  signs = true,
  virtual_text = true,
  update_in_insert = false,
  underline = true,
  severity_sort = true,
  float = {
    focusable = false,
    style = "minimal",
    border = "rounded",
    source = true,
    header = "",
    prefix = "",
  },
})

-- Defaults applied to every server
vim.lsp.config("*", {
  capabilities = require("cmp_nvim_lsp").default_capabilities(),
})

-- Pyright: prefer the project's .venv if there is one
vim.lsp.config("pyright", {
  before_init = function(_, config)
    local root = config.root_dir or vim.fn.getcwd()
    local path = root .. "/.venv/bin/python"
    if vim.fn.filereadable(path) == 1 then
      config.settings.python = config.settings.python or {}
      config.settings.python.pythonPath = path
    end
  end,
  settings = {
    python = {
      analysis = {
        autoSearchPaths = true,
        useLibraryCodeForTypes = true,
        diagnosticMode = "workspace",
      },
    },
  },
})

-- Let pyright own hover; ruff is for lint/format/code actions
vim.lsp.config("ruff", {
  on_attach = function(client)
    client.server_capabilities.hoverProvider = false
  end,
})

require("mason").setup({})
local lsp_servers = {
    "cssls",
    "tailwindcss",
    "cssmodules_ls",
    "emmet_ls", -- web
    "html",
    "jsonls",
    "jdtls",
    -- "groovyls", -- Mason installation broken, install manually if needed
    "lua_ls",
    "tflint",
    "terraformls",
    "ts_ls", -- TypeScript/JavaScript (renamed from tsserver)
    "pyright",
    "ruff",
    "yamlls",
    "bashls",
    "clangd",
    "lemminx", --xml
    "eslint",
    "kotlin_language_server",
    "templ",
}
if vim.fn.executable("go") == 1 then
  table.insert(lsp_servers, "gopls")
end

require("mason-lspconfig").setup({
  ensure_installed = lsp_servers,
  automatic_enable = {
    exclude = { "jdtls" }, -- started by ftplugin/java.lua via nvim-jdtls
  },
})

local cmp = require("cmp")
local lspkind = require("lspkind")

cmp.setup({
  sources = {
    { name = "nvim_lsp" },
  },
  snippet = {
    expand = function(args)
      vim.snippet.expand(args.body)
    end,
  },
  formatting = {
    format = lspkind.cmp_format({
      mode = "symbol",
      max_width = 50,
    }),
  },
  mapping = cmp.mapping.preset.insert({
    -- `Enter` key to confirm completion, Apparently `C-y` is canoncial vim, might try later
    ["<CR>"] = cmp.mapping.confirm({ select = true }),

    -- Ctrl+Space to trigger completion menu
    ["<C-Space>"] = cmp.mapping.complete(),

    -- Back to tab, maybe try `C-n` and `C-p` Later
    ["<Tab>"] = cmp.mapping.select_next_item(),
    ["<S-Tab>"] = cmp.mapping.select_prev_item(),
  }),
  window = {
    completion = cmp.config.window.bordered(),
    documentation = cmp.config.window.bordered(),
  },
})
