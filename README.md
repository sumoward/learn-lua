# Learn Lua — scratchpad.nvim

I use this repository as my learning and showcase space for Lua. The
sample app is **scratchpad**, a small Neovim plugin: floating notes, a
grocery quick-add, and a Pomodoro timer, all without leaving the editor
— built for my Omarchy setup, where Neovim is the daily driver and Lua
is its native configuration and plugin language.

## What it does

1. **Floating notes** — `:Scratchpad` (or `<leader>sn`) toggles a
   centred floating window over whatever I am editing. `q`/`<Esc>`
   closes it and saves to a plain Markdown file.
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
  replace regexes; a coroutine provides the timer ticker.
- `lua/scratchpad/init.lua` — the thin Neovim layer: floating window
  (`nvim_open_win`), user commands, keymaps, `vim.notify`, timers.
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

## Run the tests and demo (no Neovim needed)

```sh
lua tests/run.lua       # 18 tests, plain Lua 5.1+, no dependencies
lua examples/demo.lua   # terminal demo of the core logic
```

The same tests also run inside Neovim's LuaJIT:

```sh
nvim --headless -u NONE -c "luafile tests/run.lua" -c qa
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

## Layout

```text
lua/scratchpad/core.lua   pure-Lua logic (tested without Neovim)
lua/scratchpad/init.lua   Neovim layer: window, commands, timer
plugin/scratchpad.lua     load guard + default setup
doc/scratchpad.txt        :help scratchpad
tests/run.lua             dependency-free test runner (18 tests)
examples/demo.lua         terminal demo (+ demo-output.txt)
wiki/                     wiki page sources (Home, Ideas,
                          AI-Lessons-Learned, Build-Log)
docs/github-actions-ci.yml  CI workflow, staged (see below)
```

CI note: the workflow is staged at `docs/github-actions-ci.yml`
because the GitHub App used to push this repo cannot write
`.github/workflows/`. Copy it there to enable CI; it runs the tests on
Lua 5.1/5.4 and headless Neovim.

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
