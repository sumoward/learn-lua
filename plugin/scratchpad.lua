-- plugin/scratchpad.lua -- loaded automatically by Neovim at startup.
-- Keep this file tiny: guard against double-loading, then defer to
-- require("scratchpad").setup() in the user's config. If the user never
-- calls setup(), fall back to defaults so the commands still exist.
if vim.g.loaded_scratchpad then
  return
end
vim.g.loaded_scratchpad = true

if vim.fn.has("nvim-0.9") == 0 then
  vim.notify("scratchpad.nvim needs Neovim 0.9+", vim.log.levels.WARN)
  return
end

-- Defer default setup until after startup so a user's own setup() call
-- in init.lua (which runs before plugin files are sourced in some
-- configs, after in others) is not clobbered twice: setup() is
-- idempotent for commands/keymaps, and the last call wins.
vim.schedule(function()
  if not vim.g.scratchpad_setup_done then
    require("scratchpad").setup()
  end
end)

-- Mark explicit setup so the deferred default above can skip itself.
local scratchpad = require("scratchpad")
local user_setup = scratchpad.setup
scratchpad.setup = function(opts)
  vim.g.scratchpad_setup_done = true
  return user_setup(opts)
end
