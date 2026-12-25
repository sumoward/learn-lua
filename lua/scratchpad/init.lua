-- scratchpad -- floating notes, grocery quick-add and a Pomodoro,
-- inside Neovim. This is the editor layer only: all logic lives in
-- scratchpad.core (pure Lua, unit-tested without Neovim).

local core = require("scratchpad.core")
local uv = vim.uv or vim.loop

local M = {}

local config = {
  -- Files under stdpath("data")/scratchpad/ by default; plain text so
  -- they can be edited, grepped and synced outside the editor.
  notes_file = nil,
  grocery_file = nil,
  work_seconds = 25 * 60,
  break_seconds = 5 * 60,
  width = 0.6, -- fraction of the editor
  height = 0.6,
  keymaps = true,
}

local state = {
  buf = nil,
  win = nil,
  groceries = core.GroceryList.new(),
  pomodoro = nil, -- created in setup(), clock injected there
  timer = nil,
  notes_saved_tick = nil,
}

local function data_path(name)
  local dir = vim.fn.stdpath("data") .. "/scratchpad"
  vim.fn.mkdir(dir, "p", 448)
  return dir .. "/" .. name
end

local function storage_path(path)
  for _ = 1, 40 do
    local resolved = uv.fs_realpath(path)
    if resolved then
      return resolved
    end
    -- realpath cannot resolve a symlink whose target has not been created.
    local target = uv.fs_readlink(path)
    if not target then
      return path
    end
    if target:match("^[/\\]") or target:match("^%a:[/\\]") then
      path = target
    else
      local dir = vim.fn.fnamemodify(path, ":h")
      path = (uv.fs_realpath(dir) or dir) .. "/" .. target
    end
  end
  return nil, "too many symlinks"
end

local function read_lines(path)
  local resolved, resolve_err = storage_path(path)
  if not resolved then
    return nil, resolve_err
  end
  path = resolved
  local stat, err, code = uv.fs_stat(path)
  if code == "ENOENT" then
    return {}
  end
  if not stat then
    return nil, err
  end
  if stat.type ~= "file" then
    return nil, "not a regular file: " .. path
  end
  local ok, result = pcall(vim.fn.readfile, path)
  if not ok then
    return nil, result
  end
  return result
end

local function write_lines(path, lines)
  local resolved, resolve_err = storage_path(path)
  if not resolved then
    return nil, resolve_err
  end
  path = resolved
  local fd, temp = uv.fs_mkstemp(vim.fn.fnamemodify(path, ":h") .. "/.scratchpad-XXXXXX")
  if not fd then
    return nil, temp
  end
  local closed, err = uv.fs_close(fd)
  if closed then
    local ok, result = pcall(vim.fn.writefile, lines, temp, "s")
    if ok and result == 0 then
      local renamed
      renamed, err = uv.fs_rename(temp, path)
      if renamed then
        return true
      end
    else
      err = ok and "writefile failed" or result
    end
  end
  uv.fs_unlink(temp)
  return nil, err
end

local function report_error(action, err)
  vim.notify(action .. ": " .. tostring(err), vim.log.levels.ERROR, { title = "scratchpad" })
end

----------------------------------------------------------------------
-- Floating scratchpad window
----------------------------------------------------------------------

local function float_config()
  local columns = math.max(1, vim.o.columns)
  local lines = math.max(1, vim.o.lines - vim.o.cmdheight)
  local bordered = columns >= 3 and lines >= 3
  local border_cells = bordered and 2 or 0
  local width = math.max(1, math.min(columns - border_cells, math.floor(columns * config.width)))
  local height = math.max(1, math.min(lines - border_cells, math.floor(lines * config.height)))
  local opts = {
    relative = "editor",
    width = width,
    height = height,
    col = math.floor((columns - width - border_cells) / 2),
    row = math.floor((lines - height - border_cells) / 2),
    style = "minimal",
  }
  if bordered then
    opts.border = "rounded"
    opts.title = " scratchpad "
    opts.title_pos = "center"
  end
  return opts
end

local function notes_dirty()
  return state.buf and vim.api.nvim_buf_is_loaded(state.buf)
    and vim.api.nvim_buf_get_changedtick(state.buf) ~= state.notes_saved_tick
end

local function save_notes()
  if notes_dirty() then
    local ok, err = write_lines(config.notes_file, vim.api.nvim_buf_get_lines(state.buf, 0, -1, false))
    if not ok then
      report_error("Could not save notes to " .. config.notes_file, err)
      return false
    end
    state.notes_saved_tick = vim.api.nvim_buf_get_changedtick(state.buf)
  end
  return true
end

--- Toggle the floating notes window. Closing (q / <Esc> / toggle)
--- saves the buffer to the notes file.
function M.toggle()
  if state.win and vim.api.nvim_win_is_valid(state.win) then
    if save_notes() then
      vim.api.nvim_win_close(state.win, true)
      state.win = nil
    end
    return
  end
  local lines
  if not notes_dirty() then
    local err
    lines, err = read_lines(config.notes_file)
    if not lines then
      report_error("Could not read notes from " .. config.notes_file, err)
      return
    end
  end
  if not (state.buf and vim.api.nvim_buf_is_valid(state.buf)) then
    state.buf = vim.api.nvim_create_buf(false, true) -- unlisted, scratch
    vim.bo[state.buf].filetype = "markdown"
    vim.bo[state.buf].bufhidden = "hide"
    for _, key in ipairs({ "q", "<Esc>" }) do
      vim.keymap.set("n", key, M.toggle, { buffer = state.buf, silent = true })
    end
    vim.api.nvim_create_autocmd("BufWinLeave", {
      buffer = state.buf,
      callback = function()
        save_notes()
      end,
    })
  end
  if lines then
    vim.api.nvim_buf_set_lines(state.buf, 0, -1, false, lines)
    state.notes_saved_tick = vim.api.nvim_buf_get_changedtick(state.buf)
  end
  state.win = vim.api.nvim_open_win(state.buf, true, float_config())
  vim.api.nvim_create_autocmd("WinClosed", {
    pattern = tostring(state.win),
    once = true,
    callback = function()
      state.win = nil
      save_notes()
    end,
  })
  vim.wo[state.win].wrap = true
  vim.wo[state.win].number = false
end

----------------------------------------------------------------------
-- Groceries
----------------------------------------------------------------------

local function save_groceries(groceries)
  local ok, err = write_lines(config.grocery_file, groceries:render())
  if not ok then
    report_error("Could not save groceries to " .. config.grocery_file, err)
    return false
  end
  state.groceries = groceries
  return true
end

--- :ScratchGrocery 2x milk @dairy   -- quick-add, no window needed.
--- :ScratchGrocery                  -- show the list.
function M.grocery(args)
  args = core.trim(args or "")
  if args == "" then
    local lines = state.groceries:render()
    vim.notify(
      #lines > 0 and table.concat(lines, "\n") or "Grocery list is empty.",
      vim.log.levels.INFO,
      { title = "scratchpad groceries" }
    )
    return
  end
  local groceries = vim.deepcopy(state.groceries)
  local item, err = groceries:add(args)
  if not item then
    vim.notify(err, vim.log.levels.WARN, { title = "scratchpad" })
    return
  end
  if not save_groceries(groceries) then
    return
  end
  vim.notify(
    string.format("Added: %dx %s @%s (%d remaining)", item.qty, item.name, item.aisle, state.groceries:remaining()),
    vim.log.levels.INFO,
    { title = "scratchpad groceries" }
  )
end

--- :ScratchGroceryTick milk  -- tick off matching items.
function M.grocery_tick(args)
  args = core.trim(args or "")
  if args == "" then
    vim.notify("Usage: :ScratchGroceryTick {text}", vim.log.levels.WARN)
    return
  end
  local groceries = vim.deepcopy(state.groceries)
  local ticked = groceries:tick(args)
  if ticked > 0 and not save_groceries(groceries) then
    return
  end
  vim.notify(
    string.format("Ticked off %d item(s); %d remaining.", ticked, state.groceries:remaining()),
    vim.log.levels.INFO,
    { title = "scratchpad groceries" }
  )
end

----------------------------------------------------------------------
-- Pomodoro
----------------------------------------------------------------------

local function stop_timer()
  if state.timer then
    state.timer:stop()
    state.timer:close()
    state.timer = nil
  end
end

local function announce(event)
  local msg = event == "work-done"
      and "Work phase done — take a break. :ScratchPomodoro start for the break."
    or "Break over — back to work. :ScratchPomodoro start."
  vim.notify(msg, vim.log.levels.INFO, { title = "scratchpad pomodoro" })
end

local function ensure_timer()
  if state.timer then
    return
  end
  local timer = uv.new_timer()
  state.timer = timer
  timer:start(1000, 1000, vim.schedule_wrap(function()
    if state.timer ~= timer then
      return
    end
    local event = state.pomodoro:tick()
    if event then
      stop_timer()
      announce(event)
    end
  end))
end

--- :ScratchPomodoro [start|pause|reset|status]
function M.pomodoro(args)
  local action = core.trim(args or "")
  if action == "" then
    action = "status"
  end
  local p = state.pomodoro
  if action == "start" then
    if p:start() then
      ensure_timer()
    end
  elseif action == "pause" then
    local _, event = p:pause()
    stop_timer()
    if event then
      announce(event)
    end
  elseif action == "reset" then
    p:reset()
    stop_timer()
  elseif action ~= "status" then
    vim.notify("Usage: :ScratchPomodoro [start|pause|reset|status]", vim.log.levels.WARN)
    return
  end
  vim.notify(
    string.format("Pomodoro: %s (completed: %d)", p:status(), p.completed),
    vim.log.levels.INFO,
    { title = "scratchpad pomodoro" }
  )
end

--- Statusline component, e.g. for lualine: require("scratchpad").statusline()
function M.statusline()
  if not state.pomodoro or state.pomodoro.state == "idle" then
    return ""
  end
  return "🍅 " .. state.pomodoro:status()
end

----------------------------------------------------------------------
-- Setup
----------------------------------------------------------------------

local keymaps = {
  { "<leader>sn", function()
    M.toggle()
  end, "Scratchpad notes" },
  { "<leader>sg", ":ScratchGrocery ", "Scratchpad grocery quick-add" },
  { "<leader>sp", function()
    M.pomodoro("start")
  end, "Scratchpad pomodoro start" },
}
local owned_keymaps = {}

local function update_keymaps(enabled)
  if enabled then
    local normalized = {}
    for _, map in ipairs(keymaps) do
      vim.keymap.set("n", map[1], map[2], { desc = map[3] })
      normalized[vim.api.nvim_replace_termcodes(map[1], true, true, true)] = true
    end
    for _, installed in ipairs(vim.api.nvim_get_keymap("n")) do
      if normalized[vim.api.nvim_replace_termcodes(installed.lhs, true, true, true)] then
        owned_keymaps[installed.lhs] = installed
      end
    end
  else
    for _, existing in ipairs(vim.api.nvim_get_keymap("n")) do
      local owned = owned_keymaps[existing.lhs]
      if owned and (existing.callback and existing.callback == owned.callback
          or not existing.callback and not owned.callback and existing.rhs == owned.rhs
            and existing.desc == owned.desc) then
        vim.keymap.del("n", existing.lhs)
      end
    end
    owned_keymaps = {}
  end
end

local function resolve_path(path, option, default)
  if path == nil then
    return data_path(default)
  end
  assert(type(path) == "string" and core.trim(path) ~= "" and not path:find("\0", 1, true),
    option .. " must be a non-empty file path")
  return vim.fn.fnamemodify(path, ":p")
end

function M.setup(opts)
  assert(opts == nil or type(opts) == "table", "setup options must be a table")
  -- vim.tbl_deep_extend is how Neovim plugins merge user options into
  -- defaults; later tables win.
  local new_config = vim.tbl_deep_extend("force", config, opts or {})
  for _, option in ipairs({ "width", "height" }) do
    local value = new_config[option]
    assert(type(value) == "number" and value > 0 and value <= 1, option .. " must be a fraction in (0, 1]")
  end
  assert(type(new_config.keymaps) == "boolean", "keymaps must be a boolean")
  local pomodoro = core.Pomodoro.new({
    work_seconds = new_config.work_seconds,
    break_seconds = new_config.break_seconds,
    now = function()
      return uv.now() / 1000
    end,
  })
  new_config.notes_file = resolve_path(new_config.notes_file, "notes_file", "notes.md")
  new_config.grocery_file = resolve_path(new_config.grocery_file, "grocery_file", "groceries.md")
  assert(new_config.notes_file ~= new_config.grocery_file, "notes_file and grocery_file must be different")

  local grocery_lines, err = read_lines(new_config.grocery_file)
  if not grocery_lines then
    report_error("Could not read groceries from " .. new_config.grocery_file, err)
    return false
  end
  if state.buf and new_config.notes_file ~= config.notes_file then
    if not save_notes() then
      return false
    end
    if state.win and vim.api.nvim_win_is_valid(state.win) then
      vim.api.nvim_win_close(state.win, true)
    end
    if vim.api.nvim_buf_is_valid(state.buf) then
      vim.api.nvim_buf_delete(state.buf, { force = true })
    end
    state.buf, state.win, state.notes_saved_tick = nil, nil, nil
  end

  stop_timer()
  local first_setup = state.pomodoro == nil
  local previous_keymaps = config.keymaps
  config = new_config
  state.groceries = core.GroceryList.deserialize(table.concat(grocery_lines, "\n"))
  state.pomodoro = pomodoro

  if first_setup then
    vim.api.nvim_create_autocmd("VimLeavePre", {
      callback = function()
        save_notes()
      end,
    })
  end

  vim.api.nvim_create_user_command("Scratchpad", function()
    M.toggle()
  end, { desc = "Toggle floating scratchpad notes" })

  vim.api.nvim_create_user_command("ScratchGrocery", function(cmd)
    M.grocery(cmd.args)
  end, { nargs = "*", desc = "Quick-add a grocery item, or show the list" })

  vim.api.nvim_create_user_command("ScratchGroceryTick", function(cmd)
    M.grocery_tick(cmd.args)
  end, { nargs = "+", desc = "Tick off grocery items matching the text" })

  vim.api.nvim_create_user_command("ScratchPomodoro", function(cmd)
    M.pomodoro(cmd.args)
  end, {
    nargs = "?",
    complete = function()
      return { "start", "pause", "reset", "status" }
    end,
    desc = "Pomodoro timer: start|pause|reset|status",
  })

  if first_setup or previous_keymaps ~= config.keymaps then
    update_keymaps(config.keymaps)
  end
  vim.g.scratchpad_setup_done = true
end

-- Exposed for tests / tinkering in :lua.
M._state = state
M._config = function()
  return config
end
M.core = core

return M
