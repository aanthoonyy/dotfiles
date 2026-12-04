-- Git blame for the current line in the statusline (no inline text in the code)
return {
  {
    "lewis6991/gitsigns.nvim",
    opts = {
      current_line_blame = true,
      current_line_blame_opts = { virt_text = false, delay = 300 },
      current_line_blame_formatter = "<author>, <author_time:%R>",
    },
  },
  {
    "nvim-lualine/lualine.nvim",
    opts = function(_, opts)
      table.insert(opts.sections.lualine_x, 1, {
        function()
          return vim.b.gitsigns_blame_line
        end,
        icon = "",
        cond = function()
          return (vim.b.gitsigns_blame_line or "") ~= ""
        end,
        color = "Comment",
      })
    end,
  },
}
