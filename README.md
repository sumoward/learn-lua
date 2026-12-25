# Learn Lua — scratchpad.nvim

I use this repository as my learning and showcase space for Lua. The
sample app is **scratchpad**, a small Neovim plugin: floating notes, a
grocery quick-add, and a Pomodoro timer, all without leaving the editor
— built for my Omarchy setup, where Neovim is the daily driver and Lua
is its native configuration and plugin language.

## What it does

1. **Floating notes** — `:Scratchpad` (or `<leader>sn`) toggles a
   centred floating window over whatever I am editing. Close it with
   `q`, `<Esc>` or `:close` to save changes to a plain Markdown file.
   Exiting Neovim also saves changes if the float is still open.
2. **Grocery quick-add** — `:ScratchGrocery 2x milk @dairy` adds to a
   persistent list (duplicates bump the quantity); `:ScratchGrocery`
   shows it grouped by aisle, `:ScratchGroceryTick eggs` ticks items
   off. Stored as Markdown checkboxes I can also edit by hand.
3. **Pomodoro** — `:ScratchPomodoro start|pause|reset|status`, with a
   `vim.uv` timer, a notification when a phase ends, and a statusline
   component (`require("scratchpad").statusline()`).

## Why Lua, why this shape

Lua is the embedding language of Neovim (and awesome, and half the
games industry): tiny, fast to start, and designed to be hosted. The
plugin is split the way Lua wants to be split:

- `lua/scratchpad/core.lua` — pure Lua, zero Neovim API: grocery
  parsing/list logic, the Pomodoro state machine (clock injected), and
  notes helpers. Tables + metatables are the object system; patterns
  replace regexes; the coroutine ticker is a separate teaching example.
- `lua/scratchpad/init.lua` — the thin Neovim layer: floating window
  (`nvim_open_win`), user commands, keymaps, `vim.notify`, and a libuv
  timer that polls the core's `tick()` method.
- `plugin/scratchpad.lua` — the startup guard every plugin needs.

The core is written to the Lua 5.1 subset Neovim's LuaJIT speaks, so
the identical file runs in the editor and under a stock Lua 5.4.

## Install

With lazy.nvim:

```lua
{
  "sumoward/learn-lua",
  config = function()
    require("scratchpad").setup({
      work_seconds = 25 * 60,
      break_seconds = 5 * 60,
    })
  end,
}
```

Or put the repo on `'runtimepath'` — commands are created with
defaults if `setup()` is never called. Requires Neovim 0.9+.
See `:help scratchpad` (`doc/scratchpad.txt`).

### Configuration and storage

- `work_seconds` and `break_seconds` are positive finite numbers (25 and 5
  minutes by default). `width` and `height` are fractions in `(0, 1]`
  (both default to `0.6`); the float is clamped to fit the editor.
- `keymaps = false` disables the three default global mappings.
- `notes_file` and `grocery_file` are distinct file paths. They default to
  `notes.md` and `groceries.md` in `stdpath("data") .. "/scratchpad"`.
  Create the parent directory yourself if you supply a custom path.

Saves replace the destination atomically. Where permissions are supported,
new default storage uses a private directory (`0700`) and files (`0600`).
An unopened or unchanged note is not written; reopening a clean note reads
the latest file contents. Storage is **single-writer**: do not edit the same
dirty note or grocery list concurrently from multiple Neovim instances or
other programs. Update grocery files when the plugin is not using them.

## Run the tests and demo (no Neovim needed)

```sh
lua tests/run.lua       # plain Lua 5.1+, no dependencies
lua examples/demo.lua   # terminal demo of the core logic
```

Run the core tests under Neovim's LuaJIT and test the editor integration:

```sh
nvim --headless -u NONE -i NONE -l tests/run.lua
nvim --headless -u NONE -i NONE -l tests/nvim_test.lua
```

Terminal demo output (`examples/demo-output.txt`):

```text
== Grocery quick-add ==
added 2x milk @dairy     -> 2x milk @dairy
added sourdough @bakery  -> 1x sourdough @bakery
added 6x eggs @dairy     -> 6x eggs @dairy
added bananas @produce   -> 1x bananas @produce
added milk @dairy        -> 3x milk @dairy

GroceryList(4 items, 3 remaining)
- [ ] 1x sourdough @bakery
- [ ] 3x milk @dairy
- [ ] 1x bananas @produce
- [x] 6x eggs @dairy

== Pomodoro (fake clock, no waiting) ==
t=+   0s  work running 25:00
t=+ 600s  work running 15:00
t=+1200s  work running 05:00
t=+1500s  break done 00:00  <- work-done
completed work phases:	1
```

## Hands-on Lua lessons

Work through the [six runnable lessons](lessons/README.md) to learn Lua
through the plugin's design. Each lesson has assertions and an exercise
to try; you only need a Lua interpreter, not Neovim.

## Layout

```text
lua/scratchpad/core.lua   pure-Lua logic (tested without Neovim)
lua/scratchpad/init.lua   Neovim layer: window, commands, timer
plugin/scratchpad.lua     load guard + default setup
doc/scratchpad.txt        :help scratchpad
tests/run.lua             dependency-free core tests
tests/nvim_test.lua       headless Neovim integration tests
examples/demo.lua         terminal demo (+ demo-output.txt)
lessons/                  hands-on Lua exercises
wiki/                     standard wiki pages and build history
.github/workflows/ci.yml  Lua and Neovim tests on GitHub Actions
```

CI runs the core tests, the lessons, and compares the demo output on
Lua 5.1, Lua 5.4, and LuaJIT; it also runs both test suites on Neovim
0.9.5 and 0.10.4.

## Documentation

- Wiki: https://github.com/sumoward/learn-lua/wiki
- AI lessons learned: https://github.com/sumoward/learn-lua/wiki/AI-Lessons-Learned

Seed pages for the wiki are kept in [`wiki/`](wiki/) in this repository
until they are published to the GitHub wiki.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Participation is covered by
[CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md). For security issues, see
[SECURITY.md](SECURITY.md). Accessibility notes are in
[ACCESSIBILITY.md](ACCESSIBILITY.md).

## Licence

MIT — see [LICENSE](LICENSE).
