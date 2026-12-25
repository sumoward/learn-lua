# Topics and Structure

| File | Read it for |
| --- | --- |
| [Pure core](https://github.com/sumoward/learn-lua/blob/master/lua/scratchpad/core.lua) | Array-shaped tables, `__index` methods, Lua patterns, `nil, err`, fake clocks, and coroutine control flow |
| [Neovim adapter](https://github.com/sumoward/learn-lua/blob/master/lua/scratchpad/init.lua) | Window and buffer callbacks, scheduling a libuv timer, and atomic persistence |
| [Plugin loader](https://github.com/sumoward/learn-lua/blob/master/plugin/scratchpad.lua) | The startup guard and deferred default setup |
| [Core tests](https://github.com/sumoward/learn-lua/blob/master/tests/run.lua) | Test cases that do not need an editor or a real clock |
| [Editor tests](https://github.com/sumoward/learn-lua/blob/master/tests/nvim_test.lua) | Real commands, window events, file errors, and timer callbacks |

Trace `:ScratchGrocery 2x milk @dairy`: the adapter passes the input to
the core with a candidate list, saves that candidate, and publishes it
to memory only after the write succeeds. Quick-add merges pending
duplicates; deserialization deliberately preserves each checkbox row.

The Pomodoro command starts a libuv timer that polls `tick()`. The
core's `ticker()` coroutine is separate: it demonstrates how a caller
can resume computation, not how the plugin schedules it.
