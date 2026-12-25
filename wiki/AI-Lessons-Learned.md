# AI Lessons Learned

What Lua taught, and what the AI got wrong, building scratchpad.nvim
(Day 8, 2026-12-24).

## What Lua taught

1. **One data structure.** Tables are arrays, maps, objects and
   modules. `GroceryList` is a table of items plus a metatable whose
   `__index` points at the method table; `__tostring` makes
   `print(list)` useful. There is no class syntax to learn because
   there is no class system — just conventions (`Class.new()`,
   colon-method sugar passing `self`).
2. **Patterns are not regexes.** Lua's string patterns (`%d`, `%s`,
   `%S`, captures, non-greedy `.-`) cover the grocery quick-add grammar
   (`2x milk @dairy`) in two `string.match` calls, but there is no
   alternation and no `{n,m}` repetition. Designing the syntax around
   what patterns do well is the lesson; reaching for a regex library
   would miss the point.
3. **Multiple return values are the error idiom.** `parse` returns
   `item` or `nil, "message"`; callers check the first value. No
   exceptions needed for expected failures, and `pcall` in the test
   runner catches the unexpected ones.
4. **Closures and coroutines are core, not library.** The sort
   comparator is a closure; the Pomodoro ticker is a coroutine that
   yields remaining seconds and returns the phase-end event. The
   injected clock (`now` function) is just a closure in a table —
   dependency injection with zero ceremony.
5. **The host is the standard library.** Neovim supplies `vim.api`,
   `vim.uv` timers, `vim.notify`, `vim.tbl_deep_extend` for option
   merging. Lua itself stays tiny on purpose; every Lua program is
   really "Lua + its host", which is why the pure-core/host-layer
   split matters more here than in standalone languages.
6. **Dialects matter: LuaJIT is 5.1.** Neovim embeds LuaJIT, so the
   core avoids 5.2+ syntax (integer division `//`, bitwise operators,
   `goto`, the `utf8` library) and uses `math.floor(a / b)`. The same
   file then runs unmodified under Lua 5.4 for tests — verified both
   ways.

## What the AI got wrong / build surprises

1. **No Lua, no Neovim installed** (the recurring Day 5–7 lesson).
   Built Lua 5.4.7 from the official tarball with `make linux` — the
   whole interpreter compiles in seconds, which is itself the Lua
   pitch — and fetched the official Neovim 0.11.3 tarball to verify
   the plugin headlessly rather than shipping untested editor code.
2. **Tar extraction noise again**: ownership errors for every file in
   this sandbox (same as Zig on Day 7) broke the `&&` chain even
   though the files extracted fine. `--no-same-owner` on the Neovim
   tarball avoided it. Verify the binary, not the exit code.
3. **Plugin load-order trap**: the original build deferred default setup
   via `vim.schedule` and wrapped `setup` to record explicit calls. The
   review found that the wrapper was installed too late if the user's
   `init.lua` had already called setup. Setup itself now records success;
   a headless test checks that default startup does not replace the
   explicitly configured timer.
4. **`vim.loop` vs `vim.uv`**: the timer API was renamed in Neovim
   0.10; `local uv = vim.uv or vim.loop` keeps 0.9 working. Similarly
   `vim.bo[buf]`/`vim.wo[win]` proxy tables replaced a pile of
   `nvim_buf_set_option` calls.
5. **Timer callbacks run in a restricted context**: the `vim.uv`
   timer callback must be wrapped in `vim.schedule_wrap` before
   calling `vim.notify`/API functions, or Neovim errors about calling
   API functions in a "fast event" context. Easy to forget, hard to
   debug from a stack trace alone.

## What the review changed about our process

- **Keep the pure-core split.** The build made grocery and timer logic
  independent of Neovim; the review could then reproduce numeric and
  round-trip bugs in seconds. Use the editor integration suite for
  behavior the core cannot prove: startup order, close and quit events,
  real writes, and scheduled callbacks.
- **Test the numeric contract on every runtime.** Lua 5.1 and the
  tested LuaJIT configuration use doubles for these Lua numbers;
  Lua 5.4 also has integer arithmetic. Adding one to Lua 5.4's
  maximum integer wrapped to a negative value in review. An enormous
  decimal quantity parsed as infinity across the tested runtimes.
  Reject out-of-range input and check sums before mutating the list;
  the shared safe boundary protects the double-based runtimes too.
- **Test sequences, not just one happy-path file.** Adding milk,
  ticking it, and then adding milk again left two rows on disk.
  The original loader reused quick-add merging and restored only one
  completed row. A round-trip assertion now checks both total rows
  and remaining items; loading preserves persisted checkboxes.
- **Check that failing tests actually fail CI.** A deliberate error in a
  headless `nvim -c` invocation followed by `qa` printed a traceback
  but exited 0. The same error under `nvim -l` exited 1. The workflow
  uses `-l` to run both suites. Running against Neovim 0.9.5 and 0.10.4
  also exposed a difference in how the window API returns coordinates.
  The feedback loop is to reproduce the failure locally, encode it as
  an assertion, and run that command on every supported test runtime.
