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

-- Give the user's init.lua or plugin manager a chance to call setup() first.
vim.schedule(function()
  if not vim.g.scratchpad_setup_done then
    require("scratchpad").setup()
  end
end)
