-- Register the language (treesitter parser + LSP config now ship with
-- nvim-treesitter and nvim-lspconfig, so no manual registration needed)
vim.filetype.add({
  extension = {
    templ = "templ",
  },
})

-- Run `templ generate` every time a .templ file is saved
vim.api.nvim_create_autocmd("BufWritePost", {
  group = vim.api.nvim_create_augroup("TemplGenerate", { clear = true }),
  pattern = "*.templ",
  callback = function()
    vim.fn.jobstart("templ generate", {
      detach = true,
      on_exit = function(_, code)
        if code == 0 then
          vim.notify("templ generated", vim.log.levels.INFO)
        else
          vim.notify("templ generate failed", vim.log.levels.ERROR)
        end
      end,
    })
  end,
})
