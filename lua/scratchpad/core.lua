-- scratchpad.core -- pure-Lua logic for the scratchpad plugin.
--
-- No Neovim API in here on purpose: everything in this module runs under a
-- plain Lua interpreter, so the core logic can be unit-tested without an
-- editor (see tests/run.lua). lua/scratchpad/init.lua is the thin Neovim
-- layer on top.
--
-- Written to the Lua 5.1 subset that Neovim's LuaJIT speaks (no integer
-- division, no bitwise operators, no utf8 library), so the same file runs
-- in Neovim and under a stock Lua 5.4 interpreter.

local M = {}

local function trim(s)
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end
M.trim = trim

--- Format a number of seconds as "MM:SS" (minutes may exceed 59).
function M.format_mmss(seconds)
  seconds = math.max(0, math.floor(seconds))
  local minutes = math.floor(seconds / 60)
  return string.format("%02.0f:%02d", minutes, math.fmod(seconds, 60))
end

----------------------------------------------------------------------
-- Grocery list
----------------------------------------------------------------------
-- A grocery item is a plain table; a GroceryList is a table with a
-- metatable whose __index points at the method table below. That is
-- Lua's whole object system: tables + metatables, no classes.

local GroceryList = {}
GroceryList.__index = GroceryList
local max_quantity = 9007199254740991
local quantity_error = "quantity must be a positive integer no greater than " .. string.format("%.0f", max_quantity)

function GroceryList.new()
  return setmetatable({ items = {} }, GroceryList)
end

--- Parse one quick-add line: "2x milk @dairy", "milk", "3 eggs @bakery".
--- Returns an item table, or nil + message for invalid input.
--- Lua patterns (not regexes) do the work: %d, %s, captures in ().
function GroceryList.parse(line)
  line = trim(line or "")
  if line == "" then
    return nil, "empty grocery line"
  end
  local token, rest = line:match("^(%S-)%s*x%s+(.+)$")
  local qty = 1
  local lower = token and token:lower()
  if token and (token:match("^[-+]?%d") or token:match("^[-+]?%.%d")
      or lower:match("^[-+]?nan$") or lower:match("^[-+]?inf$") or lower:match("^[-+]?infinity$")) then
    qty = token:match("^%d+$") and tonumber(token)
    if not qty or qty < 1 or qty > max_quantity then
      return nil, quantity_error
    end
  else
    rest = line
  end
  local name, aisle = rest:match("^(.-)%s*@%s*(%S+)$")
  if not name then
    name, aisle = rest, "general"
  end
  name = trim(name)
  if name == "" then
    return nil, "grocery line has no item name: " .. line
  end
  return { name = name, qty = qty, aisle = aisle:lower(), done = false }
end

--- Add a quick-add line. Adding an item that is already on the list
--- (same name + aisle, still undone) bumps its quantity instead of
--- duplicating the row. Returns the item, or nil + message.
function GroceryList:add(line)
  local item, err = GroceryList.parse(line)
  if not item then
    return nil, err
  end
  for _, existing in ipairs(self.items) do
    if not existing.done
      and existing.name:lower() == item.name:lower()
      and existing.aisle == item.aisle then
      if item.qty > max_quantity - existing.qty then
        return nil, quantity_error
      end
      existing.qty = existing.qty + item.qty
      return existing
    end
  end
  table.insert(self.items, item)
  return item
end

--- Mark every undone item whose name contains `needle` (case-insensitive)
--- as done. Returns how many were ticked off.
function GroceryList:tick(needle)
  needle = trim(needle or ""):lower()
  if needle == "" then
    return 0
  end
  local ticked = 0
  for _, item in ipairs(self.items) do
    if not item.done and item.name:lower():find(needle, 1, true) then
      item.done = true
      ticked = ticked + 1
    end
  end
  return ticked
end

--- Items in shopping order: aisle, then name; done items sink to the end.
--- table.sort takes a comparator closure -- functions are values.
function GroceryList:sorted()
  local out = {}
  for i, item in ipairs(self.items) do
    out[i] = item
  end
  table.sort(out, function(a, b)
    if a.done ~= b.done then
      return not a.done
    end
    if a.aisle ~= b.aisle then
      return a.aisle < b.aisle
    end
    return a.name:lower() < b.name:lower()
  end)
  return out
end

function GroceryList:remaining()
  local n = 0
  for _, item in ipairs(self.items) do
    if not item.done then
      n = n + 1
    end
  end
  return n
end

--- Render as plain-text lines, e.g. "- [ ] 2x milk @dairy".
function GroceryList:render()
  local lines = {}
  for _, item in ipairs(self:sorted()) do
    lines[#lines + 1] = string.format(
      "- [%s] %dx %s @%s",
      item.done and "x" or " ",
      item.qty,
      item.name,
      item.aisle
    )
  end
  return lines
end

--- Serialise to / parse back from the render() format, so the list can
--- live in a plain text file the user can also edit by hand.
function GroceryList:serialize()
  return table.concat(self:render(), "\n")
end

function GroceryList.deserialize(text)
  local list = GroceryList.new()
  for line in (text or ""):gmatch("[^\n]+") do
    local mark, rest = line:match("^%-%s*%[([ xX])%]%s*(.+)$")
    if mark and rest then
      local item = GroceryList.parse(rest)
      if item then
        item.done = mark ~= " "
        table.insert(list.items, item)
      end
    end
  end
  return list
end

-- __tostring lets tostring(list) and print(list) do something useful.
function GroceryList:__tostring()
  return string.format(
    "GroceryList(%d items, %d remaining)",
    #self.items,
    self:remaining()
  )
end

M.GroceryList = GroceryList

----------------------------------------------------------------------
-- Pomodoro timer (state machine; the clock is injected)
----------------------------------------------------------------------
-- States: idle -> running -> paused -> running -> done.
-- `now` is a function returning seconds; injecting it makes the timer
-- deterministic in tests and lets Neovim pass vim.loop.now()/1000.

local Pomodoro = {}
Pomodoro.__index = Pomodoro

local function duration_option(value, default, name)
  if value == nil then
    return default
  end
  assert(type(value) == "number" and value > 0 and value < math.huge,
    name .. " must be a positive finite number")
  return value
end

function Pomodoro.new(opts)
  opts = opts or {}
  return setmetatable({
    work_seconds = duration_option(opts.work_seconds, 25 * 60, "work_seconds"),
    break_seconds = duration_option(opts.break_seconds, 5 * 60, "break_seconds"),
    now = opts.now or os.time,
    state = "idle", -- idle | running | paused | done
    phase = "work", -- work | break
    ends_at = nil,
    paused_remaining = nil,
    completed = 0,
  }, Pomodoro)
end

function Pomodoro:duration()
  return self.phase == "work" and self.work_seconds or self.break_seconds
end

function Pomodoro:start()
  if self.state == "running" then
    return false
  end
  if self.state == "paused" then
    self.ends_at = self.now() + self.paused_remaining
    self.paused_remaining = nil
  else
    self.ends_at = self.now() + self:duration()
  end
  self.state = "running"
  return true
end

local function finish_phase(self)
  local finished = self.phase
  if finished == "work" then
    self.completed = self.completed + 1
    self.phase = "break"
  else
    self.phase = "work"
  end
  self.state = "done"
  self.ends_at = nil
  return finished .. "-done"
end

function Pomodoro:pause()
  if self.state ~= "running" then
    return false
  end
  local remaining = self.ends_at - self.now()
  if remaining <= 0 then
    return false, finish_phase(self)
  end
  self.paused_remaining = remaining
  self.state = "paused"
  return true
end

function Pomodoro:reset()
  self.state = "idle"
  self.phase = "work"
  self.ends_at = nil
  self.paused_remaining = nil
end

--- Seconds left in the current phase (full duration when idle).
function Pomodoro:remaining()
  if self.state == "running" then
    return math.max(0, self.ends_at - self.now())
  elseif self.state == "paused" then
    return self.paused_remaining
  elseif self.state == "done" then
    return 0
  end
  return self:duration()
end

--- Advance the machine. Returns "work-done" or "break-done" exactly
--- once when a phase expires (and flips to the next phase, done),
--- otherwise nil. The caller decides how to announce it.
function Pomodoro:tick()
  if self.state ~= "running" or self.now() < self.ends_at then
    return nil
  end
  return finish_phase(self)
end

function Pomodoro:status()
  return string.format(
    "%s %s %s",
    self.phase,
    self.state,
    M.format_mmss(math.ceil(self:remaining()))
  )
end

--- A coroutine that yields the remaining seconds each time it is
--- resumed, and returns the tick() event when the phase ends.
--- Coroutines are Lua's cooperative-threading primitive: the Neovim
--- layer could drive this from a timer callback instead of polling.
function Pomodoro:ticker()
  return coroutine.create(function()
    while true do
      local event = self:tick()
      if event then
        return event
      end
      coroutine.yield(self:remaining())
    end
  end)
end

M.Pomodoro = Pomodoro

----------------------------------------------------------------------
-- Notes
----------------------------------------------------------------------
-- A note is just a list of lines with a title derived from line 1.
-- Kept deliberately dumb: the floating window edits the lines, this
-- module only knows how to title, count and search them.

local Notes = {}

function Notes.title(lines)
  for _, line in ipairs(lines or {}) do
    local text = trim(line:gsub("^#+%s*", ""))
    if text ~= "" then
      return text
    end
  end
  return "(empty note)"
end

function Notes.word_count(lines)
  local n = 0
  for _, line in ipairs(lines or {}) do
    for _ in line:gmatch("%S+") do
      n = n + 1
    end
  end
  return n
end

--- 1-based line numbers containing `needle` (case-insensitive, plain).
function Notes.find(lines, needle)
  needle = (needle or ""):lower()
  local hits = {}
  if needle == "" then
    return hits
  end
  for i, line in ipairs(lines or {}) do
    if line:lower():find(needle, 1, true) then
      hits[#hits + 1] = i
    end
  end
  return hits
end

M.Notes = Notes

return M
