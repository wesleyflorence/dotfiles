local au = vim.api.nvim_create_autocmd
local group = vim.api.nvim_create_augroup("user_general", { clear = true })

-- `q` closes utility windows
au("FileType", {
  group = group,
  pattern = { "qf", "help", "man", "lspinfo", "checkhealth" },
  callback = function(args)
    vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = args.buf, silent = true })
  end,
})
au("FileType", { group = group, pattern = "qf", command = "setlocal nobuflisted" })

au("TextYankPost", {
  group = group,
  callback = function()
    vim.hl.on_yank({ higroup = "Visual", timeout = 200 })
  end,
})

-- Don't continue comments on new lines (ftplugins re-add these, hence the autocmd)
au("BufWinEnter", {
  group = group,
  callback = function()
    vim.opt_local.formatoptions:remove({ "c", "r", "o" })
  end,
})

-- Prose filetypes
au("FileType", {
  group = group,
  pattern = { "gitcommit", "markdown" },
  callback = function()
    vim.opt_local.wrap = true
    vim.opt_local.spell = true
  end,
})

au("VimResized", { group = group, command = "tabdo wincmd =" })

-- cd to project root on buffer enter (replaces project.nvim)
local root_markers = { ".git", "pyproject.toml", "go.mod", "package.json", "Makefile" }
au("BufEnter", {
  group = group,
  callback = function(args)
    if vim.bo[args.buf].buftype ~= "" then
      return
    end
    local root = vim.fs.root(args.buf, root_markers)
    if root and root ~= vim.fn.getcwd() then
      vim.fn.chdir(root)
    end
  end,
})

-- Journal header for new daily notes
au("BufNewFile", {
  group = group,
  pattern = vim.fn.expand("~/vault/jrn/*.md"),
  command = "0put =strftime('# %Y.%m.%d')",
})

-- Show Go lint issues without focusing the popup
au("User", { group = group, pattern = "NvimGoLintPopupPost", command = "wincmd p" })
