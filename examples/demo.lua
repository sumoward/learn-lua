-- examples/demo.lua -- terminal demo of scratchpad.core, no Neovim needed.
-- Run from the repo root:  lua examples/demo.lua

package.path = "lua/?.lua;lua/?/init.lua;" .. package.path
local core = require("scratchpad.core")

print("== Grocery quick-add ==")
local list = core.GroceryList.new()
for _, line in ipairs({
  "2x milk @dairy",
  "sourdough @bakery",
  "6x eggs @dairy",
  "bananas @produce",
  "milk @dairy", -- duplicate: bumps the milk quantity to 3
}) do
  local item = list:add(line)
  print(string.format("added %-18s -> %dx %s @%s", line, item.qty, item.name, item.aisle))
end
list:tick("eggs")
print("\n" .. tostring(list))
for _, line in ipairs(list:render()) do
  print(line)
end

print("\n== Pomodoro (fake clock, no waiting) ==")
local t = 0
local p = core.Pomodoro.new({
  work_seconds = 25 * 60,
  break_seconds = 5 * 60,
  now = function()
    return t
  end,
})
p:start()
for _, advance in ipairs({ 0, 600, 600, 300 }) do
  t = t + advance
  local event = p:tick()
  print(string.format("t=+%4ds  %s%s", t, p:status(), event and ("  <- " .. event) or ""))
end
print("completed work phases:", p.completed)

print("\n== Notes helpers ==")
local lines = { "", "# Omarchy ideas", "try a floating scratchpad", "milk, eggs, sourdough" }
print("title:", core.Notes.title(lines))
print("words:", core.Notes.word_count(lines))
print("lines mentioning 'milk':", table.concat(core.Notes.find(lines, "milk"), ", "))
