-- Hide rarely used keys from the <leader> popup. They still work if typed;
-- delete a line here to bring one back.
local hidden = {
  -- top level
  "1", "2", "3", "4", "5", "6", "7", "8", "9", -- harpoon jumps
  "E", ".", "S", ":", "n", "?",
  "l", "L", -- Lazy plugin manager / LazyVim changelog (still :Lazy)
  "K", "-", "|", -- keywordprg; splits also live under <leader>w (s / v)
  -- search
  "sa", "sH", "si", "sM", "sp", "sC", 's"', "s/", "sc", "sl", "sq", "sn",
  -- find
  "fe", "fE", "fF", "fR", "fB", "fg", "fp",
  -- git
  "gi", "gI", "gp", "gP", "gD", "gS",
  -- buffers
  "bj", "bl", "br", "bP", "bp",
  -- ui toggles (kept: b d f F g h L n w Z)
  "ua", "uA", "uc", "uC", "uD", "uG", "ui", "uI", "ul", "up", "ur", "us", "uS", "uT", "uz",
  -- tabs (diffview still uses its own tab)
  "<tab>",
  -- sessions
  "q",
  -- trouble / code / debug
  "xL", "xQ", "cF", "cS", "dp",
}

local spec = {}
for _, k in ipairs(hidden) do
  table.insert(spec, { "<leader>" .. k, hidden = true })
end

return {
  "folke/which-key.nvim",
  opts = { spec = { spec } },
}
