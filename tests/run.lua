-- tests/run.lua -- dependency-free test runner for scratchpad.core.
--
-- Run from the repo root with any Lua 5.1+ interpreter:
--   lua tests/run.lua
-- or inside Neovim (LuaJIT):
--   nvim --headless -u NONE -i NONE -l tests/run.lua
--
-- No plenary/busted dependency on purpose: the core is pure Lua, so a
-- tiny assert-based harness is enough and CI needs nothing but lua.

package.path = "lua/?.lua;lua/?/init.lua;" .. package.path
local core = require("scratchpad.core")

local passed, failed = 0, 0
local function test(name, fn)
  local ok, err = pcall(fn)
  if ok then
    passed = passed + 1
    print("ok   - " .. name)
  else
    failed = failed + 1
    print("FAIL - " .. name .. "\n       " .. tostring(err))
  end
end

local function eq(actual, expected, what)
  if actual ~= expected then
    error(string.format(
      "%s: expected %s, got %s",
      what or "value",
      tostring(expected),
      tostring(actual)
    ), 2)
  end
end

----------------------------------------------------------------------
-- format_mmss
----------------------------------------------------------------------

test("format_mmss pads and rolls over", function()
  eq(core.format_mmss(0), "00:00")
  eq(core.format_mmss(65), "01:05")
  eq(core.format_mmss(25 * 60), "25:00")
  eq(core.format_mmss(90 * 60 + 7), "90:07", "minutes may exceed 59")
  eq(core.format_mmss(-5), "00:00", "negatives clamp to zero")
end)

----------------------------------------------------------------------
-- GroceryList.parse / add
----------------------------------------------------------------------

test("parse quantity, name and aisle", function()
  local item = core.GroceryList.parse("2x milk @dairy")
  eq(item.qty, 2)
  eq(item.name, "milk")
  eq(item.aisle, "dairy")
  eq(item.done, false)
end)

test("parse defaults: qty 1, aisle general", function()
  local item = core.GroceryList.parse("  sourdough  ")
  eq(item.qty, 1)
  eq(item.name, "sourdough")
  eq(item.aisle, "general")
end)

test("parse rejects empty lines with nil + message", function()
  local item, err = core.GroceryList.parse("   ")
  eq(item, nil)
  eq(type(err), "string")
end)

test("add merges duplicates by bumping quantity", function()
  local list = core.GroceryList.new()
  list:add("2x milk @dairy")
  list:add("Milk @dairy")
  eq(#list.items, 1)
  eq(list.items[1].qty, 3)
  list:add("milk @fridge") -- different aisle: separate row
  eq(#list.items, 2)
end)

test("tick marks matching items done, case-insensitively", function()
  local list = core.GroceryList.new()
  list:add("milk @dairy")
  list:add("oat milk @dairy")
  list:add("eggs @dairy")
  eq(list:tick("MILK"), 2)
  eq(list:remaining(), 1)
  eq(list:tick("milk"), 0, "already-done items are not re-ticked")
end)

test("sorted orders by aisle then name, done items last", function()
  local list = core.GroceryList.new()
  list:add("bananas @produce")
  list:add("milk @dairy")
  list:add("cheese @dairy")
  list:tick("cheese")
  local sorted = list:sorted()
  eq(sorted[1].name, "milk")
  eq(sorted[2].name, "bananas")
  eq(sorted[3].name, "cheese", "done sinks to the end")
end)

test("render + serialize/deserialize round-trips", function()
  local list = core.GroceryList.new()
  list:add("2x milk @dairy")
  list:add("eggs @dairy")
  list:tick("eggs")
  local text = list:serialize()
  eq(text, "- [ ] 2x milk @dairy\n- [x] 1x eggs @dairy")
  local back = core.GroceryList.deserialize(text)
  eq(#back.items, 2)
  eq(back:remaining(), 1)
  eq(back:serialize(), text, "round-trip is stable")
end)

test("deserialize preserves each persisted row and skips invalid rows", function()
  local list = core.GroceryList.new()
  list:add("2x milk @dairy")
  list:tick("milk")
  list:add("3x milk @dairy")
  local text = list:serialize()
  local restored = core.GroceryList.deserialize(text)
  eq(#restored.items, 2)
  eq(restored:remaining(), 1)
  eq(restored:serialize(), text)

  local edited = core.GroceryList.deserialize(text
    .. "\n- [ ] 4x milk @dairy\n- [X] eggs\n- [?] bread\n- [ ] 0x cheese")
  eq(#edited.items, 4)
  eq(edited.items[3].qty, 4)
  eq(edited.items[4].done, true)
  eq(core.GroceryList.deserialize(""):remaining(), 0)
end)

test("quantities must be positive safe integers even when merged", function()
  local list = core.GroceryList.new()
  for _, qty in ipairs({ "0", "-1", "1.5", ".5", "1e3", "NaN", "inf", "-Infinity",
      string.rep("9", 400), "9007199254740992", "9223372036854775807" }) do
    local item, err = list:add(qty .. "x milk")
    eq(item, nil, qty)
    eq(type(err), "string")
  end
  eq(#list.items, 0)
  eq(list:add("9007199254740990x milk").qty, 9007199254740990)
  eq(list:add("milk").qty, 9007199254740991)
  local item, err = list:add("milk")
  eq(item, nil)
  eq(type(err), "string")
  eq(list.items[1].qty, 9007199254740991)
  eq(list:render()[1], "- [ ] 9007199254740991x milk @general")
  eq(list:add("Chex cereal").name, "Chex cereal")
end)

test("blank tick text never changes the list", function()
  local list = core.GroceryList.new()
  eq(list:tick(""), 0)
  list:add("milk")
  eq(list:tick(nil), 0)
  eq(list:tick(" \t "), 0)
  eq(list:remaining(), 1)
  eq(list:tick(" milk "), 1)
end)

test("tostring uses the __tostring metamethod", function()
  local list = core.GroceryList.new()
  list:add("milk")
  eq(tostring(list), "GroceryList(1 items, 1 remaining)")
end)

----------------------------------------------------------------------
-- Pomodoro (fake clock injected)
----------------------------------------------------------------------

local function fake_pomodoro()
  local clock = { t = 1000 }
  local p = core.Pomodoro.new({
    work_seconds = 100,
    break_seconds = 20,
    now = function()
      return clock.t
    end,
  })
  return p, clock
end

test("pomodoro starts idle at full duration", function()
  local p = fake_pomodoro()
  eq(p.state, "idle")
  eq(p:remaining(), 100)
  eq(p:status(), "work idle 01:40")
end)

test("pomodoro counts down and fires work-done exactly once", function()
  local p, clock = fake_pomodoro()
  eq(p:start(), true)
  eq(p:start(), false, "starting twice is a no-op")
  clock.t = clock.t + 40
  eq(p:remaining(), 60)
  eq(p:tick(), nil)
  clock.t = clock.t + 60
  eq(p:tick(), "work-done")
  eq(p:tick(), nil, "event fires once only")
  eq(p.completed, 1)
  eq(p.phase, "break")
  eq(p.state, "done")
end)

test("pomodoro break phase then back to work", function()
  local p, clock = fake_pomodoro()
  p:start()
  clock.t = clock.t + 100
  eq(p:tick(), "work-done")
  eq(p:start(), true, "start begins the break")
  eq(p:remaining(), 20)
  clock.t = clock.t + 20
  eq(p:tick(), "break-done")
  eq(p.phase, "work")
  eq(p.completed, 1, "breaks do not count as completed work")
end)

test("pomodoro pause freezes remaining time", function()
  local p, clock = fake_pomodoro()
  p:start()
  clock.t = clock.t + 30
  eq(p:pause(), true)
  clock.t = clock.t + 9999
  eq(p:remaining(), 70, "paused clock does not run")
  eq(p:tick(), nil)
  p:start() -- resume
  clock.t = clock.t + 70
  eq(p:tick(), "work-done")
end)

test("pomodoro pause at or after the deadline completes exactly once", function()
  for _, advance in ipairs({ 100, 101 }) do
    local p, clock = fake_pomodoro()
    p:start()
    clock.t = clock.t + advance
    local paused, event = p:pause()
    eq(paused, false)
    eq(event, "work-done")
    eq(p.state, "done")
    eq(p.completed, 1)
    eq(p:tick(), nil)
    p:start()
    clock.t = clock.t + 20
    local break_paused, break_event = p:pause()
    eq(break_paused, false)
    eq(break_event, "break-done")
    eq(p.completed, 1)
  end
end)

test("pomodoro rounds up fractional seconds until expiry", function()
  local t = 0
  local p = core.Pomodoro.new({ work_seconds = 1, now = function() return t end })
  p:start()
  t = 0.6
  eq(p:status(), "work running 00:01")
  p:pause()
  eq(p:status(), "work paused 00:01")
  p:start()
  t = 1
  eq(p:tick(), "work-done")
  eq(p:status(), "break done 00:00")
end)

test("pomodoro duration options must be positive finite numbers", function()
  for _, name in ipairs({ "work_seconds", "break_seconds" }) do
    for _, duration in ipairs({ 0, -1, 0 / 0, math.huge, -math.huge, "5", false }) do
      local ok, err = pcall(core.Pomodoro.new, { [name] = duration })
      eq(ok, false)
      eq(err:find(name, 1, true) ~= nil, true)
    end
  end
  eq(core.Pomodoro.new().work_seconds, 1500)
  eq(core.Pomodoro.new({ work_seconds = 0.5, break_seconds = 1.5 }):remaining(), 0.5)
end)

test("pomodoro reset returns to idle work", function()
  local p, clock = fake_pomodoro()
  p:start()
  clock.t = clock.t + 10
  p:reset()
  eq(p.state, "idle")
  eq(p.phase, "work")
  eq(p:remaining(), 100)
end)

test("pomodoro ticker coroutine yields remaining, returns event", function()
  local p, clock = fake_pomodoro()
  p:start()
  local co = p:ticker()
  local ok, remaining = coroutine.resume(co)
  eq(ok, true)
  eq(remaining, 100)
  clock.t = clock.t + 100
  local ok2, event = coroutine.resume(co)
  eq(ok2, true)
  eq(event, "work-done")
  eq(coroutine.status(co), "dead")
end)

----------------------------------------------------------------------
-- Notes
----------------------------------------------------------------------

test("notes title skips blanks and markdown hashes", function()
  eq(core.Notes.title({ "", "  ", "# Shopping ideas", "milk" }), "Shopping ideas")
  eq(core.Notes.title({}), "(empty note)")
  eq(core.Notes.title({ "plain first line" }), "plain first line")
end)

test("notes word_count counts across lines", function()
  eq(core.Notes.word_count({ "one two", "  three  ", "" }), 3)
  eq(core.Notes.word_count({}), 0)
end)

test("notes find returns 1-based matching line numbers", function()
  local hits = core.Notes.find({ "Milk", "eggs", "oat milk" }, "milk")
  eq(#hits, 2)
  eq(hits[1], 1)
  eq(hits[2], 3)
  eq(#core.Notes.find({ "milk" }, ""), 0, "empty needle matches nothing")
end)

----------------------------------------------------------------------

print(string.format("\n%d passed, %d failed", passed, failed))
if failed > 0 then
  os.exit(1)
end
