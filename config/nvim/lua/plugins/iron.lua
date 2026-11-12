-- REPL-driven dev: send code from the buffer to a live REPL (SLIME-style).
-- Python uses IPython with %autoreload so redefinitions take effect live.
local function python_repl()
  -- Prefer the project's venv IPython (has your deps), else global ipython
  local venv = vim.fn.getcwd() .. "/.venv/bin/ipython"
  local cmd = vim.fn.executable(venv) == 1 and venv or "ipython"
  return {
    cmd,
    "--no-autoindent",
    "--no-confirm-exit",
    "--InteractiveShellApp.extensions=autoreload",
    "--InteractiveShellApp.exec_lines=%autoreload 2",
  }
end

return {
  "Vigemus/iron.nvim",
  cmd = { "IronRepl", "IronRestart", "IronFocus", "IronHide", "IronAttach" },
  keys = {
    -- <leader>r = eval (SLIME/evil muscle memory): paragraph in normal, selection in visual
    { "<leader>r", function() require("iron.core").send_paragraph() end, desc = "Eval paragraph (def/block)" },
    { "<leader>r", function() require("iron.core").visual_send() end, mode = "v", desc = "Eval selection" },
    { "<C-c><C-c>", function() require("iron.core").send_paragraph() end, desc = "Eval paragraph" },
    { "<C-c><C-c>", function() require("iron.core").visual_send() end, mode = "v", desc = "Eval selection" },
    -- everything else under <leader>i (iron)
    { "<leader>ii", "<cmd>IronRepl<cr>", desc = "Toggle REPL" },
    { "<leader>iR", "<cmd>IronRestart<cr>", desc = "Restart REPL" },
    { "<leader>if", "<cmd>IronFocus<cr>", desc = "Focus REPL" },
    { "<leader>ih", "<cmd>IronHide<cr>", desc = "Hide REPL" },
    { "<leader>il", function() require("iron.core").send_line() end, desc = "Send line" },
    { "<leader>ib", function() require("iron.core").send_file() end, desc = "Send buffer" },
    { "<leader>ic", function() require("iron.core").send_code_block(false) end, desc = "Send # %% cell" },
    { "<leader>in", function() require("iron.core").send_code_block(true) end, desc = "Send cell & next" },
    { "<leader>iu", function() require("iron.core").send_until_cursor() end, desc = "Send until cursor" },
    { "<leader>is", function() require("iron.core").run_motion("send_motion") end, desc = "Send motion" },
    { "<leader>ik", function() require("iron.core").send(nil, string.char(3)) end, desc = "Interrupt (C-c)" },
    { "<leader>ix", function() require("iron.core").send(nil, string.char(12)) end, desc = "Clear" },
    { "<leader>iq", function() require("iron.core").close_repl() end, desc = "Quit REPL" },
  },
  config = function()
    local view = require("iron.view")
    require("iron.core").setup({
      config = {
        scratch_repl = true,
        close_window_on_exit = true,
        -- side-by-side on wide screens (Fold unfolded / desktop), stacked on narrow
        repl_open_cmd = view.split.vertical.botright(function()
          return math.floor(vim.o.columns * 0.45)
        end),
        repl_definition = {
          python = {
            command = python_repl,
            format = require("iron.fts.common").bracketed_paste_python,
            block_dividers = { "# %%", "#%%" },
          },
        },
      },
      highlight = { italic = true },
      ignore_blank_lines = true,
    })
  end,
}
