local api = vim.api
local uv = vim.uv or vim.loop
local mode = vim.env.SCRATCHPAD_TEST_CHILD

vim.opt.runtimepath:prepend(vim.fn.getcwd())

if mode == "pre-setup" then
  local scratchpad = require("scratchpad")
  scratchpad.setup({ keymaps = false, work_seconds = 3 })
  local pomodoro = scratchpad._state.pomodoro
  vim.cmd("runtime plugin/scratchpad.lua")
  local drained = false
  vim.schedule(function()
    drained = true
  end)
  assert(vim.wait(1000, function() return drained end))
  assert(scratchpad._state.pomodoro == pomodoro)
  assert(pomodoro.work_seconds == 3)
  assert(vim.fn.maparg("<leader>sn", "n") == "")
  return
elseif mode == "leave" then
  vim.cmd("runtime plugin/scratchpad.lua")
  assert(vim.wait(1000, function() return vim.fn.exists(":Scratchpad") == 2 end))
  vim.cmd.Scratchpad()
  api.nvim_buf_set_lines(0, 0, -1, false, { "saved before quitting" })
  vim.cmd.qa()
  return
end

local temp = vim.fn.tempname()
local original_data = vim.env.XDG_DATA_HOME
local original_state = vim.env.XDG_STATE_HOME
local original_notify = vim.notify
local notifications = {}
local passed = 0

local function test(name, fn)
  fn()
  passed = passed + 1
  print("ok   - " .. name)
end

local function eq(actual, expected)
  assert(vim.deep_equal(actual, expected),
    ("expected %s, got %s"):format(vim.inspect(expected), vim.inspect(actual)))
end

local function child(name)
  local old_data = vim.env.XDG_DATA_HOME
  vim.env.XDG_DATA_HOME = temp .. "/" .. name
  vim.env.SCRATCHPAD_TEST_CHILD = name
  local output = vim.fn.system({
    vim.v.progpath, "--headless", "-u", "NONE", "-i", "NONE", "-l", "tests/nvim_test.lua",
  })
  vim.env.XDG_DATA_HOME = old_data
  vim.env.SCRATCHPAD_TEST_CHILD = nil
  assert(vim.v.shell_error == 0, output)
end

local function open_and_edit(lines)
  vim.cmd.Scratchpad()
  assert(vim.api.nvim_win_get_config(0).relative == "editor")
  api.nvim_buf_set_lines(0, 0, -1, false, lines)
end

local ok, err = xpcall(function()
  vim.env.XDG_DATA_HOME = temp .. "/default"
  vim.env.XDG_STATE_HOME = temp .. "/state"
  vim.notify = function(msg, level)
    notifications[#notifications + 1] = { msg, level }
  end
  local scratchpad
  local notes
  local groceries

  test("default startup and private storage", function()
    vim.cmd("runtime plugin/scratchpad.lua")
    assert(vim.wait(1000, function() return vim.fn.exists(":Scratchpad") == 2 end))
    scratchpad = require("scratchpad")
    local config = scratchpad._config()
    notes, groceries = config.notes_file, config.grocery_file
    eq(notes, temp .. "/default/nvim/scratchpad/notes.md")
    vim.cmd.Scratchpad()
    eq(api.nvim_buf_get_lines(0, 0, -1, false), { "" })
    vim.cmd.Scratchpad()
    eq(vim.fn.filereadable(notes), 0)
    open_and_edit({ "first note" })
    vim.cmd.Scratchpad()
    vim.cmd("ScratchGrocery 2x milk @dairy")
    if uv.os_uname().sysname ~= "Windows_NT" then
      eq(vim.fn.getfperm(vim.fn.fnamemodify(notes, ":h")), "rwx------")
      eq(vim.fn.getfperm(notes), "rw-------")
      eq(vim.fn.getfperm(groceries), "rw-------")
    end
  end)

  test("pre-source setup survives plugin startup", function()
    child("pre-setup")
  end)

  test("quick-add macro passes item text to the grocery command", function()
    local path = temp .. "/macro-groceries.md"
    scratchpad.setup({ grocery_file = path })
    local leader = vim.g.mapleader or "\\"
    vim.fn.setreg("a", leader .. "sg2x oat milk @dairy\r")
    api.nvim_feedkeys("@a", "nx", false)
    eq(vim.fn.readfile(path), { "- [ ] 2x oat milk @dairy" })
    scratchpad.setup({ grocery_file = groceries })
  end)

  test("repeat setup stops the timer and removes only its own mappings", function()
    scratchpad.setup({ work_seconds = 5 })
    vim.cmd("ScratchPomodoro start")
    local timer = assert(scratchpad._state.timer)
    vim.keymap.set("n", "<leader>sn", "<Nop>")
    vim.keymap.set("n", "<leader>sx", scratchpad.toggle)
    scratchpad.setup({ keymaps = false })
    assert(timer:is_closing())
    eq(scratchpad._state.timer, nil)
    eq(vim.fn.maparg("<leader>sn", "n"), "<Nop>")
    assert(vim.fn.maparg("<leader>sx", "n", false, true).callback)
    eq(vim.fn.maparg("<leader>sg", "n"), "")
    eq(vim.fn.maparg("<leader>sp", "n"), "")
    scratchpad.setup({ keymaps = true })
    vim.keymap.set("n", "<leader>sg", ":ScratchGrocery ")
    scratchpad.setup({ keymaps = false })
    eq(vim.fn.maparg("<leader>sg", "n"), ":ScratchGrocery ")
  end)

  test("buffer-local mappings do not hide plugin globals from cleanup", function()
    local lhs = "<leader>sg"
    local function has_global()
      local key = api.nvim_replace_termcodes(lhs, true, true, true)
      for _, map in ipairs(api.nvim_get_keymap("n")) do
        if api.nvim_replace_termcodes(map.lhs, true, true, true) == key then
          return true
        end
      end
      return false
    end

    vim.keymap.set("n", lhs, "<Nop>", { buffer = true })
    scratchpad.setup({ keymaps = true })
    eq(has_global(), true)
    scratchpad.setup({ keymaps = false })
    eq(has_global(), false)
    local mapping = vim.fn.maparg(lhs, "n", false, true)
    eq(mapping.buffer, 1)
    eq(mapping.rhs, "<Nop>")
    vim.keymap.del("n", lhs, { buffer = true })
  end)

  test("invalid setup leaves the current editor state intact", function()
    local before = scratchpad._state.pomodoro
    for name, value in pairs({
      width = 0, height = 1.5, work_seconds = math.huge, break_seconds = 0 / 0,
      notes_file = " \t", grocery_file = false, keymaps = "false",
    }) do
      local valid, message = pcall(scratchpad.setup, { [name] = value })
      eq(valid, false)
      assert(message:find(name, 1, true), message)
    end
    eq(scratchpad._state.pomodoro == before, true)
  end)

  test("notes save on close, reload external edits, and switch files", function()
    open_and_edit({ "close saves this" })
    vim.cmd.close()
    eq(vim.fn.readfile(notes), { "close saves this" })
    assert(vim.fn.writefile({ "external edit" }, notes) == 0)
    vim.cmd.Scratchpad()
    eq(api.nvim_buf_get_lines(0, 0, -1, false), { "external edit" })
    assert(vim.fn.writefile({ "another external edit" }, notes) == 0)
    vim.cmd.Scratchpad()
    eq(vim.fn.readfile(notes), { "another external edit" })

    open_and_edit({ "buffer change saves this" })
    local alternate = api.nvim_create_buf(false, true)
    api.nvim_win_set_buf(0, alternate)
    eq(vim.fn.readfile(notes), { "buffer change saves this" })
    vim.cmd.close()

    local new_notes = temp .. "/new-notes.md"
    assert(vim.fn.writefile({ "new file" }, new_notes) == 0)
    open_and_edit({ "save to old file before switching" })
    local old_buffer = scratchpad._state.buf
    scratchpad.setup({ notes_file = new_notes })
    eq(api.nvim_buf_is_valid(old_buffer), false)
    eq(vim.fn.readfile(notes), { "save to old file before switching" })
    vim.cmd.Scratchpad()
    eq(api.nvim_buf_get_lines(0, 0, -1, false), { "new file" })
    vim.cmd.Scratchpad()
    eq(vim.fn.readfile(new_notes), { "new file" })
  end)

  test("unloading notes does not erase the saved file", function()
    local path = scratchpad._config().notes_file
    open_and_edit({ "keep this note" })
    vim.cmd.Scratchpad()
    local buffer = scratchpad._state.buf
    vim.cmd("bunload " .. buffer)
    assert(api.nvim_buf_is_valid(buffer) and not api.nvim_buf_is_loaded(buffer))
    scratchpad.setup({ notes_file = temp .. "/after-unload.md" })
    eq(vim.fn.readfile(path), { "keep this note" })
  end)

  test("dirty notes survive a failed write and save when retried", function()
    local directory = temp .. "/notes-later"
    local path = directory .. "/notes.md"
    scratchpad.setup({ notes_file = path })
    open_and_edit({ "retry this" })
    vim.cmd.Scratchpad()
    eq(notifications[#notifications][2], vim.log.levels.ERROR)
    assert(api.nvim_win_is_valid(scratchpad._state.win))
    vim.cmd.close()
    vim.fn.mkdir(directory)
    vim.cmd.Scratchpad()
    eq(api.nvim_buf_get_lines(0, 0, -1, false), { "retry this" })
    vim.cmd.Scratchpad()
    eq(vim.fn.readfile(path), { "retry this" })
  end)

  test("VimLeavePre saves dirty notes with the float still open", function()
    child("leave")
    eq(vim.fn.readfile(temp .. "/leave/nvim/scratchpad/notes.md"), { "saved before quitting" })
  end)

  test("grocery changes reach disk or leave memory unchanged", function()
    vim.cmd("ScratchGroceryTick milk")
    vim.cmd("ScratchGrocery 3x milk @dairy")
    eq(vim.fn.readfile(groceries), { "- [ ] 3x milk @dairy", "- [x] 2x milk @dairy" })
    scratchpad.setup()
    eq(#scratchpad._state.groceries.items, 2)
    eq(scratchpad._state.groceries:remaining(), 1)
    scratchpad.grocery_tick("  ")
    eq(scratchpad._state.groceries:remaining(), 1)

    local backup = groceries .. ".backup"
    assert(uv.fs_rename(groceries, backup))
    vim.fn.mkdir(groceries)
    vim.cmd("ScratchGrocery 2x milk @dairy")
    eq(notifications[#notifications][2], vim.log.levels.ERROR)
    vim.cmd("ScratchGroceryTick milk")
    eq(notifications[#notifications][2], vim.log.levels.ERROR)
    eq(vim.fn.glob(vim.fn.fnamemodify(groceries, ":h") .. "/.scratchpad-*"), "")
    eq(scratchpad._state.groceries:render(), { "- [ ] 3x milk @dairy", "- [x] 2x milk @dairy" })
    assert(vim.fn.delete(groceries, "d") == 0)
    assert(uv.fs_rename(backup, groceries))
    vim.cmd("ScratchGrocery 2x milk @dairy")
    eq(vim.fn.readfile(groceries), { "- [ ] 5x milk @dairy", "- [x] 2x milk @dairy" })
  end)

  test("atomic saves update symlink targets without replacing the links", function()
    if uv.os_uname().sysname == "Windows_NT" then
      return
    end
    local previous = scratchpad._config()
    local targets = temp .. "/storage-targets"
    vim.fn.mkdir(targets)
    local notes_target = targets .. "/notes.md"
    local grocery_target = targets .. "/groceries.md"
    local notes_link = temp .. "/notes-link.md"
    local grocery_link = temp .. "/groceries-link.md"
    assert(vim.fn.writefile({ "original note" }, notes_target) == 0)
    assert(uv.fs_symlink("storage-targets/notes.md", notes_link))
    assert(uv.fs_symlink("storage-targets/groceries.md", grocery_link))
    scratchpad.setup({ notes_file = notes_link, grocery_file = grocery_link })
    vim.cmd.Scratchpad()
    eq(api.nvim_buf_get_lines(0, 0, -1, false), { "original note" })
    api.nvim_buf_set_lines(0, 0, -1, false, { "changed note" })
    vim.cmd.Scratchpad()
    vim.cmd("ScratchGrocery eggs")
    eq(uv.fs_readlink(notes_link), "storage-targets/notes.md")
    eq(uv.fs_readlink(grocery_link), "storage-targets/groceries.md")
    eq(vim.fn.readfile(notes_target), { "changed note" })
    eq(vim.fn.readfile(grocery_target), { "- [ ] 1x eggs @general" })
    scratchpad.setup(previous)
  end)

  test("tiny editors get valid float geometry", function()
    vim.o.columns, vim.o.lines = 12, 4
    for _, fraction in ipairs({ 0.01, 1 }) do
      scratchpad.setup({ width = fraction, height = fraction })
      vim.cmd.Scratchpad()
      local win = api.nvim_win_get_config(0)
      local row = type(win.row) == "table" and win.row[false] or win.row
      local col = type(win.col) == "table" and win.col[false] or win.col
      assert(win.width >= 1 and win.width <= vim.o.columns)
      assert(win.height >= 1 and win.height <= vim.o.lines)
      assert(row >= 0 and row == math.floor(row))
      assert(col >= 0 and col == math.floor(col))
      vim.cmd.Scratchpad()
    end
  end)

  test("Pomodoro polling and late pause announce completion", function()
    scratchpad.setup({ work_seconds = 0.1, break_seconds = 0.1 })
    vim.cmd("ScratchPomodoro start")
    assert(vim.wait(3000, function() return scratchpad._state.pomodoro.completed == 1 end))
    eq(scratchpad._state.timer, nil)
    assert(notifications[#notifications][1]:find("Work phase done", 1, true))
    vim.cmd("ScratchPomodoro start")
    vim.wait(150, function() return false end)
    vim.cmd("ScratchPomodoro pause")
    eq(scratchpad._state.timer, nil)
    eq(scratchpad._state.pomodoro.state, "done")
    assert(notifications[#notifications - 1][1]:find("Break over", 1, true))
  end)
end, debug.traceback)

vim.notify = original_notify
vim.env.XDG_DATA_HOME = original_data
vim.env.XDG_STATE_HOME = original_state
vim.fn.delete(temp, "rf")
if not ok then
  error(err, 0)
end
print(("%d Neovim integration tests passed"):format(passed))
