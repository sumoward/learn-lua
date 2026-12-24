# Ideas

Extension ideas discovered while building scratchpad.nvim:

1. **Waybar/Omarchy bridge** — write the Pomodoro state to a file the
   Waybar custom module (see learn-zig's omarchy-sysmon) can read, so
   the countdown shows in the bar while Neovim is unfocused. A shared
   JSON state file is the whole protocol.
2. **Grocery sync with the shared list** — the grocery file is plain
   Markdown checkboxes; a tiny exporter/importer could round-trip it
   with the household shared grocery list instead of a second list.
3. **Telescope picker** — pick a past note/grocery item with
   telescope.nvim; the core already exposes plain tables to feed it.
4. **Per-project scratchpads** — key the notes file by git root
   (`vim.fs.root`) so each repo gets its own scratchpad, falling back
   to the global one outside a repo.
5. **Egg-timer presets in the Pomodoro** — `:ScratchPomodoro egg 6m`
   reusing the state machine; the egg-timer series (Days 58–63) will
   want exactly this core.
6. **plenary/busted test port** — the dependency-free runner is enough
   here, but porting one spec file to plenary would teach the
   ecosystem's idiomatic test style and async testing with
   `plenary.async` for the timer path.
7. **Health check** — a `:checkhealth scratchpad` provider
   (`lua/scratchpad/health.lua`) reporting Neovim version, data-dir
   writability and timer availability; the standard plugin-polish step.
8. **awesome WM sibling** — the same core (groceries/Pomodoro) behind
   an awesome widget would prove the pure-core split pays off across
   Lua hosts, which is Lua's whole reason to exist.
