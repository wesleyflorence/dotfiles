return {
  { "nvim-tree/nvim-web-devicons" },

  -- Telescope
  { 'nvim-telescope/telescope-fzf-native.nvim', build = 'make' },

  -- Git
  {
    "NeogitOrg/neogit",
    dependencies = {
      "nvim-lua/plenary.nvim",         -- required
      "sindrets/diffview.nvim",        -- optional - Diff integration
      "nvim-telescope/telescope.nvim", -- optional
    },
    config = true
  },

  -- Debugging
  { "mfussenegger/nvim-dap" },
  { "rcarriga/nvim-dap-ui" },
  { "rcarriga/cmp-dap" }, -- source from nvim-dap REPL
  { "theHamsta/nvim-dap-virtual-text" },

  -- LSP
  { "neovim/nvim-lspconfig" },
  { "mason-org/mason.nvim" },
  { "mason-org/mason-lspconfig.nvim" },

  -- Autocompletion (snippets use core vim.snippet)
  { "hrsh7th/nvim-cmp" },
  { "hrsh7th/cmp-nvim-lsp" },
  { "onsails/lspkind.nvim" },

  -- Golang
  { 'crispgm/nvim-go' },

  -- Java
  { "mfussenegger/nvim-jdtls" },

}
