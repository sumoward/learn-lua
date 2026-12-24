-- scratchpad -- floating notes, grocery quick-add and a Pomodoro,
-- inside Neovim. This is the editor layer only: all logic lives in
-- scratchpad.core (pure Lua, unit-tested without Neovim).

local core = require("scratchpad.core")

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
}

local function data_path(name)
  local dir = vim.fn.stdpath("data") .. "/scratchpad"
  vim.fn.mkdir(dir, "p")
  return dir .. "/" .. name
end

local function read_lines(path)
  if vim.fn.filereadable(path) == 0 then
    return {}
  end
  return vim.fn.readfile(path)
end

local function write_lines(path, lines)
  vim.fn.writefile(lines, path)
end

----------------------------------------------------------------------
-- Floating scratchpad window
----------------------------------------------------------------------

local function float_config()
  local width = math.floor(vim.o.columns * config.width)
  local height = math.floor(vim.o.lines * config.height)
  return {
    relative = "editor",
    width = width,
    height = height,
    col = math.floor((vim.o.columns - width) / 2),
    row = math.floor((vim.o.lines - height) / 2),
    style = "minimal",
    border = "rounded",
    title = " scratchpad ",
    title_pos = "center",
  }
end

local function save_notes()
  if state.buf and vim.api.nvim_buf_is_valid(state.buf) then
    write_lines(config.notes_file, vim.api.nvim_buf_get_lines(state.buf, 0, -1, false))
  end
end

--- Toggle the floating notes window. Closing (q / <Esc> / toggle)
--- saves the buffer to the notes file.
function M.toggle()
  if state.win and vim.api.nvim_win_is_valid(state.win) then
    save_notes()
    vim.api.nvim_win_close(state.win, true)
    state.win = nil
    return
  end
  if not (state.buf and vim.api.nvim_buf_is_valid(state.buf)) then
    state.buf = vim.api.nvim_create_buf(false, true) -- unlisted, scratch
    vim.api.nvim_buf_set_lines(state.buf, 0, -1, false, read_lines(config.notes_file))
    vim.bo[state.buf].filetype = "markdown"
    vim.bo[state.buf].bufhidden = "hide"
    for _, key in ipairs({ "q", "<Esc>" }) do
      vim.keymap.set("n", key, M.toggle, { buffer = state.buf, silent = true })
    end
  end
  state.win = vim.api.nvim_open_win(state.buf, true, float_config())
  vim.wo[state.win].wrap = true
  vim.wo[state.win].number = false
end

----------------------------------------------------------------------
-- Groceries
----------------------------------------------------------------------

local function save_groceries()
  write_lines(config.grocery_file, state.groceries:render())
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
  local item, err = state.groceries:add(args)
  if not item then
    vim.notify(err, vim.log.levels.WARN, { title = "scratchpad" })
    return
  end
  save_groceries()
  vim.notify(
    string.format("Added: %dx %s @%s (%d remaining)", item.qty, item.name, item.aisle, state.groceries:remaining()),
    vim.log.levels.INFO,
    { title = "scratchpad groceries" }
  )
end

--- :ScratchGroceryTick milk  -- tick off matching items.
function M.grocery_tick(args)
  local ticked = state.groceries:tick(core.trim(args or ""))
  save_groceries()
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
  -- vim.uv is the modern name; vim.loop is the pre-0.10 alias.
  local uv = vim.uv or vim.loop
  state.timer = uv.new_timer()
  state.timer:start(1000, 1000, vim.schedule_wrap(function()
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
    p:pause()
    stop_timer()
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

function M.setup(opts)
  -- vim.tbl_deep_extend is how Neovim plugins merge user options into
  -- defaults; later tables win.
  config = vim.tbl_deep_extend("force", config, opts or {})
  config.notes_file = config.notes_file or data_path("notes.md")
  config.grocery_file = config.grocery_file or data_path("groceries.md")

  state.groceries = core.GroceryList.deserialize(
    table.concat(read_lines(config.grocery_file), "\n")
  )
  local uv = vim.uv or vim.loop
  state.pomodoro = core.Pomodoro.new({
    work_seconds = config.work_seconds,
    break_seconds = config.break_seconds,
    now = function()
      return uv.now() / 1000
    end,
  })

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

  if config.keymaps then
    vim.keymap.set("n", "<leader>sn", M.toggle, { desc = "Scratchpad notes" })
    vim.keymap.set("n", "<leader>sg", ":ScratchGrocery ", { desc = "Scratchpad grocery quick-add" })
    vim.keymap.set("n", "<leader>sp", ":ScratchPomodoro start<CR>", { desc = "Scratchpad pomodoro start" })
  end
end

-- Exposed for tests / tinkering in :lua.
M._state = state
M._config = function()
  return config
end
M.core = core

return M
