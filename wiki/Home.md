# Learn Lua

My learning and showcase space for Lua. Day 8 of the learn-repo series
(one sample app per day, 2026-12-17 to 2027-02-17).

## Sample app: scratchpad.nvim

A small Neovim plugin for my Omarchy setup:

1. **Floating notes** — `:Scratchpad` toggles a centred floating
   window; closing saves plain Markdown under `stdpath("data")`.
2. **Grocery quick-add** — `:ScratchGrocery 2x milk @dairy`,
   `:ScratchGroceryTick eggs`; the list persists as Markdown
   checkboxes grouped by aisle.
3. **Pomodoro** — `:ScratchPomodoro start|pause|reset|status` with a
   `vim.uv` timer, phase-end notifications and a statusline component.

## The shape of it

- `lua/scratchpad/core.lua` — pure Lua, no Neovim API: grocery
  parsing/list, Pomodoro state machine with an injected clock, notes
  helpers. Unit-tested under stock Lua and under LuaJIT.
- `lua/scratchpad/init.lua` — the Neovim layer: `nvim_open_win`
  floating window, `nvim_create_user_command`, keymaps, `vim.notify`.
- `plugin/scratchpad.lua` — load guard and default setup.

18 tests (`lua tests/run.lua`), a terminal demo
(`lua examples/demo.lua`), and `:help scratchpad` in
`doc/scratchpad.txt`. Verified headlessly in Neovim 0.11.3 as well as
under Lua 5.4.7.

## Pages

- [Ideas](Ideas) — extension ideas found while building
- [AI-Lessons-Learned](AI-Lessons-Learned) — what the AI got wrong,
  what Lua taught
- [Build-Log](Build-Log) — short build log for Day 8
