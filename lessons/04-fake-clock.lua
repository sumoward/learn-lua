-- This one-phase timer takes a clock function instead of reading os.time.
-- Nothing here sleeps: callers choose both the clock and when to poll.
local function new_timer(now, duration)
  local deadline = now() + duration
  local state = "running"
  return function()
    if state == "running" and now() >= deadline then
      state = "done"
      return state, "work-done"
    end
    return state
  end
end

local t = 100
local tick = new_timer(function() return t end, 25)
t = 124
local state, event = tick()
assert(state == "running" and event == nil)
t = 125
state, event = tick()
assert(state == "done" and event == "work-done")
state, event = tick()
assert(state == "done" and event == nil)

-- Try: start another timer at 125 and jump past its deadline. Assert
-- that it still completes exactly once. Why would == be wrong above?
print("ok - fake clock")
