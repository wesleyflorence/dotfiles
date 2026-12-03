vim.opt_local.shiftwidth = 4
vim.opt_local.tabstop = 4

-- REPL: <leader>r... sends to a Herdr split via config/herdr_repl.lua.
-- iron.nvim (in-Neovim REPL) stays available under <leader>i... as a fallback.
local repl = require("config.herdr_repl")
local map = vim.keymap.set
local buf = vim.api.nvim_get_current_buf()

local function send_paragraph()
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  if not lines[row]:match("%S") then
    return
  end
  local first, last = row, row
  while first > 1 and lines[first - 1]:match("%S") do
    first = first - 1
  end
  while last < #lines and lines[last + 1]:match("%S") do
    last = last + 1
  end
  repl.send_range(first, last)
end

local function send_current_cell()
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local first, last = 1, #lines
  for i = row, 1, -1 do
    if lines[i]:match("^%s*#%s*%%%%") then
      first = i + 1
      break
    end
  end
  for i = row + 1, #lines do
    if lines[i]:match("^%s*#%s*%%%%") then
      last = i - 1
      break
    end
  end
  if first > last then
    return vim.notify("No Python cell body to send", vim.log.levels.WARN)
  end
  repl.send_range(first, last)
end

local function send_current_scope()
  local ok, node = pcall(vim.treesitter.get_node)
  if not ok or not node then
    return vim.notify("No Treesitter node under cursor", vim.log.levels.WARN)
  end
  local scope_types = { class_definition = true, function_definition = true }
  local found
  while node and not found do
    if scope_types[node:type()] then
      found = node
    end
    node = node:parent()
  end
  if not found then
    return vim.notify("Cursor is not inside a Python class or function", vim.log.levels.WARN)
  end
  local parent = found:parent()
  if parent and parent:type() == "decorated_definition" then
    found = parent
  end
  local start_row, _, end_row, end_col = found:range()
  if end_col == 0 then
    end_row = math.max(start_row, end_row - 1)
  end
  repl.send_range(start_row + 1, end_row + 1)
end

local function insert_breakpoint()
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local indent = vim.api.nvim_get_current_line():match("^%s*") or ""
  vim.api.nvim_buf_set_lines(buf, row, row, false, { indent .. "breakpoint()" })
  vim.api.nvim_win_set_cursor(0, { row + 1, #indent })
end

local function run_pytest(opts)
  opts = opts or {}
  local file = vim.api.nvim_buf_get_name(buf)
  local dir = file ~= "" and vim.fn.fnamemodify(file, ":p:h") or vim.fn.getcwd()
  local name = file ~= "" and vim.fn.fnamemodify(file, ":t") or ""
  local cmd = { "uv", "run", "--with", "pytest", "pytest", "-q" }
  if not opts.all then
    if name == "solution.py" and vim.fn.filereadable(dir .. "/test_solution.py") == 1 then
      table.insert(cmd, "test_solution.py")
    elseif name:match("^test_.*%.py$") then
      table.insert(cmd, name)
    end
  end
  vim.cmd("botright 12split")
  vim.cmd("enew")
  vim.fn.jobstart(cmd, { cwd = dir, term = true })
  vim.cmd("startinsert")
end

local function show_repl_cheatsheet()
  local lines = {
    "Python REPL Cheatsheet",
    "",
    "IPython basics",
    "  ?obj / obj?       inspect object help",
    "  ??obj / obj??     inspect source when available",
    "  %timeit expr      benchmark an expression",
    "  %run file.py      run a file in the REPL namespace",
    "  %debug            post-mortem debugger after an exception",
    "  %reset -f         clear user namespace",
    "  _ / __ / ___      previous results",
    "  !cmd              run a shell command",
    "",
    "pdb / ipdb",
    "  n / s / r / c     next / step / return / continue",
    "  l / ll            list source / long list",
    "  p / pp expr       print / pretty-print",
    "  w / u / d         where / up / down the stack",
    "  b LINE / cl NUM   set / clear breakpoint",
    "  interact          console in the current frame",
    "  q                 quit debugger",
    "",
    "Neovim (sends to a Herdr split in this tab)",
    "  <leader>r  (vis)  send selection",
    "  <C-c><C-c>        send paragraph / selection",
    "  <leader>rl / rp   send line / paragraph",
    "  <leader>rs{motion} send motion",
    "  <leader>rf        send function/class",
    "  <leader>rc        send # %% cell",
    "  <leader>rb        send whole buffer",
    "  <leader>ro / rO   open IPython split right / below",
    "  <leader>rv        pick any terminal as target",
    "  <leader>rx        reset target to this tab",
    "  <leader>rd        insert breakpoint()",
    "  <leader>rt / rT   pytest this file / all",
    "",
    "Press q or Esc to close.",
  }
  local width = 58
  local height = math.min(#lines, math.max(18, vim.o.lines - 6))
  local cheat_buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(cheat_buf, 0, -1, false, lines)
  vim.bo[cheat_buf].bufhidden = "wipe"
  vim.bo[cheat_buf].modifiable = false
  local win = vim.api.nvim_open_win(cheat_buf, true, {
    relative = "editor",
    width = width,
    height = height,
    row = math.max(0, math.floor((vim.o.lines - height) / 2) - 1),
    col = math.max(0, math.floor((vim.o.columns - width) / 2)),
    border = "rounded",
    title = " IPython / pdb ",
    title_pos = "center",
    style = "minimal",
  })
  local close = function()
    if vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
    end
  end
  map("n", "q", close, { buffer = cheat_buf, silent = true })
  map("n", "<Esc>", close, { buffer = cheat_buf, silent = true })
end

local function opts(desc, extra)
  return vim.tbl_extend("force", { buffer = buf, silent = true, desc = desc }, extra or {})
end

map("x", "<leader>r", repl.send_visual, opts("Send selection"))
map("x", "<C-c><C-c>", repl.send_visual, opts("Send selection"))
map("n", "<C-c><C-c>", send_paragraph, opts("Send paragraph"))
map("n", "<leader>rl", function() repl.send_range(vim.fn.line("."), vim.fn.line(".")) end, opts("Send line"))
map("n", "<leader>rp", send_paragraph, opts("Send paragraph"))
map("n", "<leader>rs", repl.operator, opts("Send motion", { expr = true }))
map("n", "<leader>rf", send_current_scope, opts("Send function/class"))
map("n", "<leader>rc", send_current_cell, opts("Send # %% cell"))
map("n", "<leader>rb", function() repl.send_range(1, vim.api.nvim_buf_line_count(buf)) end, opts("Send buffer"))
map("n", "<leader>ro", function() repl.open("right") end, opts("Open REPL split right"))
map("n", "<leader>rO", function() repl.open("down") end, opts("Open REPL split below"))
map("n", "<leader>rv", repl.pick, opts("Pick REPL target"))
map("n", "<leader>rx", repl.reset, opts("Reset REPL target"))
map("n", "<leader>rd", insert_breakpoint, opts("Insert breakpoint()"))
map("n", "<leader>rt", run_pytest, opts("pytest this file"))
map("n", "<leader>rT", function() run_pytest({ all = true }) end, opts("pytest all"))
map("n", "<leader>r?", show_repl_cheatsheet, opts("REPL cheatsheet"))

local ok, which_key = pcall(require, "which-key")
if ok then
  which_key.add({ { "<leader>r", group = "repl (herdr)", buffer = buf } })
end
