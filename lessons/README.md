# Learn Lua by rebuilding parts of scratchpad.nvim

Run these exercises from the repository root with Lua 5.1, Lua 5.4, or
LuaJIT. No Neovim or external packages are needed. Each file starts with
a working example and ends with a “Try” exercise. Change the example,
predict what will happen, and rerun it. An assertion failure tells you
which expectation your change broke.

| Lesson | Run from the repo root | What you will practice |
| --- | --- | --- |
| [1. Tables and metatables](01-tables.lua) | `lua lessons/01-tables.lua` | Dense arrays, maps, and `__index` |
| [2. Methods](02-methods.lua) | `lua lessons/02-methods.lua` | Explicit `self`, colon calls, and dispatch |
| [3. Patterns and errors](03-patterns.lua) | `lua lessons/03-patterns.lua` | Quick-add syntax and `nil, err` |
| [4. Fake clocks](04-fake-clock.lua) | `lua lessons/04-fake-clock.lua` | Inject a clock and test a deadline without sleeping |
| [5. Coroutines](05-coroutines.lua) | `lua lessons/05-coroutines.lua` | Yield, resume, return, and polling |
| [6. Core and host adapter](06-host-adapter.lua) | `lua lessons/06-host-adapter.lua` | Persistence callbacks, atomic replacement, and failure tests |

Run them all with:

```sh
for lesson in lessons/*.lua; do lua "$lesson" || exit 1; done
```

The scripts are independent examples, not imports from the plugin. After
an exercise, compare it with the [pure core](../lua/scratchpad/core.lua)
or [Neovim adapter](../lua/scratchpad/init.lua).
