-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here

-- HandBrake's C style is inconsistent, so any whole-file formatter (clangd/clang-format)
-- rewrites hundreds of untouched lines. Never format-on-save there; :LazyFormat still works manually.
vim.api.nvim_create_autocmd({ "BufReadPost", "BufNewFile" }, {
  group = vim.api.nvim_create_augroup("handbrake_no_autoformat", { clear = true }),
  pattern = vim.fn.expand("~") .. "/Documents/HandBrake/*",
  callback = function(args)
    vim.b[args.buf].autoformat = false
  end,
})
