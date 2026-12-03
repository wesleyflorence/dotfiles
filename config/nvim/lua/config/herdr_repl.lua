-- SLIME-style REPL over Herdr: send code from this buffer to another Herdr
-- terminal with `hc send` (bracketed paste + Enter).
--
-- Safety: without an explicit pick, code only ever goes to a split in the
-- SAME Herdr tab as this Neovim. If there is none, nothing is sent; open one
-- (<leader>ro) or pick a terminal anywhere (<leader>rv), e.g. on a phone where
-- there's no room for a split.
local M = {}

-- { address = "t7", picked = bool } for this Neovim session
M.target = nil

local function notify(msg, level)
  vim.notify(msg, level or vim.log.levels.INFO, { title = "herdr repl" })
end

function M.in_herdr()
  return vim.env.HC_TERMINAL_ID ~= nil and vim.fn.executable("hc") == 1
end

local function json_cmd(cmd)
  local res = vim.system(cmd, { text = true }):wait()
  if res.code ~= 0 then
    return nil, vim.trim(res.stderr ~= "" and res.stderr or res.stdout)
  end
  local ok, data = pcall(vim.json.decode, res.stdout)
  if not ok then
    return nil, "bad JSON from " .. cmd[1]
  end
  return data
end

-- This Neovim's pane id and the other terminals in its tab, from the window layout.
local function my_tab()
  if vim.fn.executable("herdr-app") ~= 1 then
    return nil, "herdr-app not on PATH"
  end
  local layout, err = json_cmd({ "herdr-app", "ls" })
  if not layout then
    return nil, err
  end
  local me = vim.env.HC_TERMINAL_ID
  for _, space in ipairs(layout.spaces or {}) do
    for _, tab in ipairs(space.tabs or {}) do
      local mine, others = nil, {}
      for _, t in ipairs(tab.terminals or {}) do
        if t.terminal == me then
          mine = t
        else
          table.insert(others, t)
        end
      end
      if mine then
        return { pane = mine.pane, siblings = others, space = space.name }
      end
    end
  end
  return nil, "this terminal (" .. me .. ") isn't shown in the Herdr window"
end

local function is_live(address)
  local data = json_cmd({ "hc", "ls", "--json" })
  for _, t in ipairs(data and data.terminals or {}) do
    if t.address == address then
      return t.state == "live"
    end
  end
  return false
end

-- REPL command: uv first (uses the project's env + deps when in a uv project,
-- else an ephemeral one), then the project's .venv, then a global ipython.
function M.repl_argv(dir)
  local flags = {
    "--no-autoindent",
    "--no-confirm-exit",
    "--InteractiveShellApp.extensions=autoreload",
    "--InteractiveShellApp.exec_lines=%autoreload 2",
  }
  local cmd
  if vim.fn.executable("uv") == 1 then
    cmd = { "uv", "run", "--with", "ipython", "--with", "ipdb", "ipython" }
  elseif vim.fn.executable(dir .. "/.venv/bin/ipython") == 1 then
    cmd = { dir .. "/.venv/bin/ipython" }
  else
    cmd = { "ipython" }
  end
  -- pane.split has no cwd option, so cd in a tiny shell first
  return vim.list_extend(
    { "env", "PYTHONBREAKPOINT=ipdb.set_trace", "sh", "-c", 'cd "$0" && exec "$@"', dir },
    vim.list_extend(cmd, flags)
  )
end

local function choose(items, prompt, on_choice)
  vim.ui.select(items, {
    prompt = prompt,
    format_item = function(t)
      return string.format("%-12s %-12s %s", t.address, t.agent or "-", t.where or t.cwd or "")
    end,
  }, on_choice)
end

-- Resolve where to send. Calls cb(address) or notifies and stops.
function M.resolve(cb)
  if not M.in_herdr() then
    return notify("Not running inside Herdr (no $HC_TERMINAL_ID)", vim.log.levels.WARN)
  end

  -- An explicit pick wins while that terminal is alive
  if M.target and M.target.picked then
    if is_live(M.target.address) then
      return cb(M.target.address)
    end
    notify("Picked terminal " .. M.target.address .. " is gone; falling back to this tab", vim.log.levels.WARN)
    M.target = nil
  end

  local tab, err = my_tab()
  if not tab then
    return notify("Can't read Herdr layout: " .. err .. "\nUse <leader>rv to pick a terminal.", vim.log.levels.WARN)
  end

  local sibs = tab.siblings
  if #sibs == 0 then
    M.target = nil
    return notify("No other split in this tab, so nothing was sent.\n<leader>ro opens a REPL split, <leader>rv picks any terminal.", vim.log.levels.WARN)
  end

  -- Remembered same-tab target still here?
  if M.target then
    for _, s in ipairs(sibs) do
      if s.terminal == M.target.address then
        return cb(s.terminal)
      end
    end
  end

  if #sibs == 1 then
    M.target = { address = sibs[1].terminal, picked = false }
    return cb(sibs[1].terminal)
  end

  local items = vim.tbl_map(function(s)
    return { address = s.terminal, agent = s.app, where = "this tab" }
  end, sibs)
  choose(items, "Send to which split?", function(choice)
    if choice then
      M.target = { address = choice.address, picked = false }
      cb(choice.address)
    end
  end)
end

local function dedent(lines)
  local min
  for _, l in ipairs(lines) do
    if l:match("%S") then
      local n = #l:match("^%s*")
      min = (min == nil or n < min) and n or min
    end
  end
  if not min or min == 0 then
    return lines
  end
  return vim.tbl_map(function(l)
    return l:sub(min + 1)
  end, lines)
end

function M.send_lines(lines)
  lines = dedent(lines)
  while #lines > 0 and not lines[#lines]:match("%S") do
    table.remove(lines)
  end
  while #lines > 0 and not lines[1]:match("%S") do
    table.remove(lines, 1)
  end
  if #lines == 0 then
    return
  end
  local text = table.concat(lines, "\n")
  M.resolve(function(address)
    vim.system({ "hc", "send", address, text }, { text = true }, function(res)
      if res.code ~= 0 then
        vim.schedule(function()
          notify("hc send to " .. address .. " failed: " .. vim.trim(res.stderr .. res.stdout), vim.log.levels.ERROR)
        end)
        return
      end
      -- IPython leaves a pasted multi-line cell open; one more Enter runs it
      if #lines > 1 then
        vim.system({ "hc", "keys", address, "enter" })
      end
    end)
  end)
end

function M.send_range(first, last) -- 1-based, inclusive
  M.send_lines(vim.api.nvim_buf_get_lines(0, first - 1, last, false))
end

-- Open a REPL split right of (or below) this Neovim, then keep focus here.
function M.open(direction)
  if not M.in_herdr() then
    return notify("Not running inside Herdr", vim.log.levels.WARN)
  end
  local tab, err = my_tab()
  if not tab then
    return notify("Can't read Herdr layout: " .. err, vim.log.levels.ERROR)
  end
  local argv = M.repl_argv(vim.fn.getcwd())
  local res, oerr = json_cmd({
    "herdr-app", "do", "pane.split",
    "--direction", direction or "right",
    "--pane", tab.pane,
    "--argv", vim.json.encode(argv),
  })
  if not res or not res.terminal then
    return notify("Couldn't open REPL split: " .. (oerr or vim.inspect(res)), vim.log.levels.ERROR)
  end
  M.target = { address = res.terminal, picked = false }
  vim.system({ "herdr-app", "do", "pane.focus", "--terminal", vim.env.HC_TERMINAL_ID })
  notify("REPL " .. res.terminal .. " opened")
end

-- Pick any live terminal (any space/machine) as the target.
function M.pick()
  if not M.in_herdr() then
    return notify("Not running inside Herdr", vim.log.levels.WARN)
  end
  local data, err = json_cmd({ "hc", "ls", "--json" })
  if not data then
    return notify("hc ls failed: " .. err, vim.log.levels.ERROR)
  end
  local items = {}
  for _, t in ipairs(data.terminals or {}) do
    if t.state == "live" and t.address ~= vim.env.HC_TERMINAL_ID then
      table.insert(items, t)
    end
  end
  if #items == 0 then
    return notify("No other live terminals", vim.log.levels.WARN)
  end
  choose(items, "Send REPL code to:", function(choice)
    if choice then
      M.target = { address = choice.address, picked = true }
      notify("REPL target: " .. choice.address .. " (" .. (choice.where or "") .. ")")
    end
  end)
end

-- Forget an explicit pick; go back to same-tab splits only.
function M.reset()
  M.target = nil
  notify("REPL target reset to this tab's split")
end

-- Operator for <leader>rs{motion}
function M.operator(kind)
  if kind == nil then
    vim.o.operatorfunc = "v:lua.require'config.herdr_repl'.operator"
    return "g@"
  end
  local first, last = vim.fn.line("'["), vim.fn.line("']")
  M.send_range(first, last)
end

function M.send_visual()
  local first, last = vim.fn.line("v"), vim.fn.line(".")
  if first > last then
    first, last = last, first
  end
  vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
  M.send_range(first, last)
end

return M
