# Build Log

## Day 8 — 2026-12-24 — learn-lua

1. Checked the live repo first: scaffold-only at `8956fa38`
   (ACCESSIBILITY.md already added by the community-standards fill
   job on 2026-12-19), so no duplicate work.
2. Neither Lua nor Neovim was installed. Built Lua 5.4.7 from the
   official lua.org tarball (`make linux`, seconds) and fetched the
   official Neovim 0.11.3 tarball for headless verification.
3. Wrote `lua/scratchpad/core.lua` (pure Lua: GroceryList with
   metatables and pattern-based quick-add parsing, Pomodoro state
   machine with injected clock and a coroutine ticker, Notes helpers),
   `lua/scratchpad/init.lua` (floating window, commands, keymaps,
   `vim.uv` timer, notifications, statusline), and
   `plugin/scratchpad.lua` (load guard + deferred default setup).
4. Tests: 18 dependency-free tests in `tests/run.lua`, all passing
   under Lua 5.4.7 and again under Neovim's LuaJIT. Headless Neovim
   run verified the real plugin: commands registered, floating window
   opens (`relative = "editor"`), notes save on close, grocery
   commands persist Markdown checkboxes, a 2-second Pomodoro expires,
   notifies and increments the completed count. `luac -p` clean on all
   three source files.
5. README rewritten with install/run instructions and the real
   terminal demo output; `doc/scratchpad.txt` help file added; CI
   staged at `docs/github-actions-ci.yml` (GitHub App cannot write
   `.github/workflows/`); wiki sources in `wiki/` (Home, Ideas,
   AI-Lessons-Learned, Build-Log) pending GitHub wiki-UI publish, as
   on Days 1–7. Scaffold community files (LICENSE, CONTRIBUTING,
   SECURITY, ACCESSIBILITY, CODE_OF_CONDUCT, templates) left
   untouched. About description/topics are not exposed by the
   connector.
6. Next: Day 9 learn-bash — dotfiles/Omarchy bootstrap checker.
