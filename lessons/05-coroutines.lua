local remaining = 2
local function tick()
  if remaining <= 0 then
    return "work-done"
  end
end

local ticker = coroutine.create(function()
  while true do
    local event = tick()
    if event then
      return event
    end
    coroutine.yield(remaining)
  end
end)

local ok, value = coroutine.resume(ticker)
assert(ok and value == 2 and coroutine.status(ticker) == "suspended")
remaining = 1
ok, value = coroutine.resume(ticker)
assert(ok and value == 1 and coroutine.status(ticker) == "suspended")
remaining = 0
ok, value = coroutine.resume(ticker)
assert(ok and value == "work-done" and coroutine.status(ticker) == "dead")
ok, value = coroutine.resume(ticker)
assert(not ok and type(value) == "string")

-- yield suspends work; return ends it. Neither runs in the background.
-- Scratchpad's libuv callback polls tick() directly; it does not resume
-- the teaching coroutine. Try: set remaining to 0 before the first resume
-- and update the assertions for a coroutine that never yields.
print("ok - coroutine yield and return")
