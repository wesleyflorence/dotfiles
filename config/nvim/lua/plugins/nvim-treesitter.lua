-- nvim-treesitter `main` branch (the `master` branch is frozen and does not
-- support Neovim 0.12). Requires the `tree-sitter` CLI to compile parsers.
local ensure = {
  "lua", "python", "typescript", "javascript", "tsx", "json", "yaml",
  "html", "css", "bash", "go", "java", "kotlin", "markdown",
  "markdown_inline", "vim", "vimdoc", "templ",
}

return {
  "nvim-treesitter/nvim-treesitter",
  branch = "main",
  lazy = false,
  build = ":TSUpdate",
  config = function()
    local ts = require("nvim-treesitter")
    ts.install(ensure)

    local no_indent = { yaml = true }
    vim.api.nvim_create_autocmd("FileType", {
      group = vim.api.nvim_create_augroup("user_treesitter", { clear = true }),
      callback = function(args)
        local lang = vim.treesitter.language.get_lang(args.match)
        if not lang then
          return
        end
        local function start()
          if not pcall(vim.treesitter.start, args.buf, lang) then
            return false
          end
          if not no_indent[lang] then
            vim.bo[args.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
          end
          return true
        end
        -- auto-install missing parsers on first open (old `auto_install = true`)
        if not start() and vim.tbl_contains(ts.get_available(), lang) then
          ts.install(lang):await(function()
            vim.schedule(start)
          end)
        end
      end,
    })
  end,
}
