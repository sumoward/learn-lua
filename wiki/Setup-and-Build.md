# Setup and Build

There is no compilation step or Lua package dependency. Clone the project
and run these commands from its root:

```sh
git clone https://github.com/sumoward/learn-lua.git
cd learn-lua
lua tests/run.lua
lua examples/demo.lua
for lesson in lessons/*.lua; do lua "$lesson" || exit 1; done
```

For the editor, use Neovim 0.9 or later. Add `sumoward/learn-lua` in your
plugin manager or prepend the clone to `runtimepath`. For a one-off run,
start Neovim from the clone with `nvim --cmd 'set runtimepath^=.'`.
Try `:Scratchpad`, `:ScratchGrocery 2x milk @dairy`, and
`:ScratchPomodoro start`. See the [project README](https://github.com/sumoward/learn-lua/blob/master/README.md)
for configuration and storage paths.

For integration tests and the same core tests under Neovim's LuaJIT:

```sh
nvim --headless -u NONE -i NONE -l tests/run.lua
nvim --headless -u NONE -i NONE -l tests/nvim_test.lua
```

The integration suite uses isolated storage. CI runs the core tests, demo
comparison, and lessons under Lua 5.1, Lua 5.4, and LuaJIT; it runs both
test suites under Neovim 0.9.5 and 0.10.4.

Default notes and groceries live under `stdpath("data") .. "/scratchpad"`.
Atomic replacement is not a lock: use one writer for each file, and edit
the grocery file by hand only when the plugin is not using it.
