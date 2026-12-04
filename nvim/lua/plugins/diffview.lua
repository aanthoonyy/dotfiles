-- VS Code-style colors: old side all red, new side all green,
-- with a stronger shade on the exact characters that changed
local function set_review_colors()
  local light = vim.o.background == "light"
  local c = light
      and { del = "#f8d8cc", del_text = "#f0ae9a", add = "#e4edc6", add_text = "#c6dc8c", fill = "#d6cfb8" }
    or { del = "#4b1f22", del_text = "#7a2a2f", add = "#2a3a20", add_text = "#3f5a28", fill = "#3a3a3a" }
  local hl = vim.api.nvim_set_hl
  hl(0, "ReviewDelLine", { bg = c.del })
  hl(0, "ReviewDelText", { bg = c.del_text })
  hl(0, "ReviewAddLine", { bg = c.add })
  hl(0, "ReviewAddText", { bg = c.add_text })
  hl(0, "ReviewFiller", { fg = c.fill })
end

-- :Accept / :Reject the change under the cursor (or a visual selection).
-- Accept stages it, Reject undoes it (unstages in "Staged", reverts your file in "Changes").
local function review_action(accept, opts)
  local wins = vim.tbl_filter(function(w)
    return vim.wo[w].diff
  end, vim.api.nvim_tabpage_list_wins(0))
  local cur = vim.api.nvim_get_current_win()
  local other
  for _, w in ipairs(wins) do
    if w ~= cur then
      other = w
    end
  end
  if #wins ~= 2 or not other then
    return vim.notify("Not in a :Review diff", vim.log.levels.WARN)
  end

  local cur_buf, other_buf = vim.api.nvim_get_current_buf(), vim.api.nvim_win_get_buf(other)
  -- the left pane is the old side
  local in_old = vim.api.nvim_win_get_position(cur)[2] < vim.api.nvim_win_get_position(other)[2]

  -- accept = new -> old, reject = old -> new
  -- (in "Changes": old = staged copy, new = your file; in "Staged": old = last commit, new = staged copy)
  local push = (accept and not in_old) or (not accept and in_old)
  local changed = push and other_buf or cur_buf
  if not vim.bo[changed].modifiable then
    return vim.notify(accept and "Already accepted" or "Can't change history", vim.log.levels.WARN)
  end
  local range = opts.range > 0 and (opts.line1 .. "," .. opts.line2) or ""
  vim.cmd(range .. (push and "diffput" or "diffget"))
  vim.api.nvim_buf_call(changed, function()
    vim.b.autoformat = false -- never let format-on-save rewrite the file mid-review
    vim.cmd("silent write")
  end)
  -- move on to the next change, like clicking down the list in VS Code
  vim.cmd("diffupdate")
  if opts.range == 0 or opts.line1 == opts.line2 then
    vim.cmd("normal! ]c")
  end
end

-- review-only commands + keys, added to each review buffer and removed on close
local review_cmds = {
  accept = { "Accept", { range = true, desc = "Accept change" }, function(o) review_action(true, o) end },
  reject = { "Reject", { range = true, desc = "Reject change" }, function(o) review_action(false, o) end },
  next = { "ReviewNext", { desc = "Next change" }, function() vim.cmd("normal! ]c") end },
  prev = { "ReviewPrev", { desc = "Previous change" }, function() vim.cmd("normal! [c") end },
  stage = { "Stage", { desc = "Stage / unstage file" }, function() require("diffview.actions").toggle_stage_entry() end },
  discard = { "Discard", { desc = "Discard file's changes" }, function() require("diffview.actions").restore_entry() end },
  stageall = { "StageAll", { desc = "Stage all files" }, function() require("diffview.actions").stage_all() end },
  unstageall = { "UnstageAll", { desc = "Unstage all files" }, function() require("diffview.actions").unstage_all() end },
  done = { "Done", { desc = "Close review" }, "DiffviewClose" },
}
local review_bufs = {}
local seen_files = {}

local function add_review_cmds(buf, diff_window)
  if review_bufs[buf] then
    return
  end
  review_bufs[buf] = true
  vim.api.nvim_buf_call(buf, function()
    for name, c in pairs(review_cmds) do
      vim.api.nvim_buf_create_user_command(buf, c[1], c[3], c[2])
      -- lowercase :accept etc. (also with a visual '<,'> range)
      vim.cmd(
        ("cnoreabbrev <buffer> <expr> %s getcmdtype() ==# ':' && getcmdline() =~# '^\\(''<,''>\\)\\=%s$' ? '%s' : '%s'"):format(
          name, name, c[1], name
        )
      )
    end
  end)
  if diff_window then
    local map = function(mode, lhs, rhs)
      vim.keymap.set(mode, lhs, rhs, { buffer = buf, desc = "Review" })
    end
    map("n", "dp", "<cmd>Accept<cr>")
    map("n", "do", "<cmd>Reject<cr>")
    map("x", "dp", ":Accept<cr>")
    map("x", "do", ":Reject<cr>")
  end
end

local function remove_review_cmds()
  for buf in pairs(review_bufs) do
    if vim.api.nvim_buf_is_valid(buf) then
      vim.api.nvim_buf_call(buf, function()
        for name, c in pairs(review_cmds) do
          pcall(vim.api.nvim_buf_del_user_command, buf, c[1])
          pcall(vim.cmd, "cunabbrev <buffer> " .. name)
        end
      end)
      for _, m in ipairs({ { "n", "dp" }, { "n", "do" }, { "x", "dp" }, { "x", "do" } }) do
        pcall(vim.keymap.del, m[1], m[2], { buffer = buf })
      end
    end
  end
  review_bufs = {}
  seen_files = {}
end

-- cheat sheet shown at the top of g?
local review_help = {
  "  YOUR REVIEW COMMANDS",
  "  :next / :prev            ]c / [c       next / previous change",
  "  :accept                  dp            accept change, go to next",
  "  :reject                  do            reject change, go to next",
  "  V + :accept / :reject    V + dp / do   only the selected lines",
  "  :stage                   -             stage / unstage whole file",
  "  :discard                 X             throw away file's changes",
  "  :stageall / :unstageall  S / U         every file at once",
  "  :done                    <leader>gV    close the review",
  "  OLD (left, red) = going away    NEW (right, green) = coming in",
}

local function add_review_help()
  local HelpPanel = require("diffview.ui.panels.help_panel").HelpPanel
  local update, render = HelpPanel.update_components, HelpPanel.render
  HelpPanel.update_components = function(self)
    update(self)
    self.state.height = self.state.height + #review_help + 1
    for _, l in ipairs(review_help) do
      self.state.width = math.max(self.state.width, vim.fn.strdisplaywidth(l) + 2)
    end
  end
  HelpPanel.render = function(self)
    render(self)
    local comp = self.components.heading.comp
    comp:add_line()
    for i, l in ipairs(review_help) do
      comp:add_line(l, i == 1 and "Statement" or nil)
    end
  end
end

-- diffview hides "Changes" once everything is staged; keep it so it's obvious you're done
local function keep_changes_section()
  local name = "diffview.scene.views.diff.render"
  local render = require(name)
  package.loaded[name] = function(panel)
    render(panel)
    local files = panel.render_data and panel.files
    if files and #files.working == 0 and (#files.staged > 0 or #files.conflicting > 0) then
      local comp = panel.components.working.title.comp
      comp:add_text("Changes ", "DiffviewFilePanelTitle")
      comp:add_text("(0)", "DiffviewFilePanelCounter")
      comp:ln()
      panel.components.working.files.comp:add_line("  nothing left to review", "Comment")
      panel.components.working.margin.comp:add_line()
    end
  end
end

-- jump to the first change the first time each file is opened in a review
local function jump_to_first_change(winid)
  local function jump()
    if not vim.api.nvim_win_is_valid(winid) then
      return
    end
    vim.api.nvim_win_call(winid, function()
      vim.api.nvim_win_set_cursor(winid, { 1, 0 })
      -- line 1 itself may be the first change
      if vim.fn.diff_hlID(1, 1) == 0 and vim.fn.diff_filler(1) == 0 then
        vim.cmd("normal! ]c")
      end
    end)
    vim.api.nvim_set_current_win(winid)
  end
  -- diffview finishes laying out (and focusing its file panel) after this hook
  vim.schedule(function()
    vim.defer_fn(jump, 100)
  end)
end

vim.api.nvim_create_user_command("Review", "DiffviewOpen", { desc = "Review changes" })
vim.cmd([[cnoreabbrev <expr> review getcmdtype() ==# ':' && getcmdline() ==# 'review' ? 'Review' : 'review']])
vim.api.nvim_create_autocmd("FileType", {
  pattern = "DiffviewFiles",
  callback = function(ev)
    add_review_cmds(ev.buf, false)
  end,
})

return {
  "sindrets/diffview.nvim",
  cmd = { "DiffviewOpen", "DiffviewFileHistory" },
  config = function(_, opts)
    require("diffview").setup(opts)
    add_review_help()
    keep_changes_section()
  end,
  opts = {
    hooks = {
      view_closed = remove_review_cmds,
      diff_buf_win_enter = function(bufnr, winid, ctx)
        add_review_cmds(bufnr, true)
        -- folds exist but start open; zM closes unchanged sections, zR opens them again
        vim.wo[winid].foldenable = true
        vim.wo[winid].foldlevel = 99

        set_review_colors()

        -- label each side so it's obvious what you're comparing
        local name = vim.api.nvim_buf_get_name(bufnr)
        local what = not name:match("^diffview://") and "your file"
          or name:match("/%.git/:0:/") and "staged (accepted so far)"
          or "last commit"
        if ctx.symbol == "a" then
          vim.wo[winid].winbar = "%#ReviewDelText# OLD %* " .. what .. "  ·  red = going away"
        elseif ctx.symbol == "b" then
          if not seen_files[name] then
            seen_files[name] = true
            jump_to_first_change(winid)
          end
          vim.wo[winid].winbar = "%#ReviewAddText# NEW %* " .. what .. "  ·  green = coming in"
        end

        local filler = "DiffDelete:ReviewFiller"
        if ctx.symbol == "a" then
          vim.wo[winid].winhighlight = table.concat({
            "DiffAdd:ReviewDelLine",
            "DiffChange:ReviewDelLine",
            "DiffText:ReviewDelText",
            filler,
          }, ",")
        elseif ctx.symbol == "b" then
          vim.wo[winid].winhighlight = table.concat({
            "DiffAdd:ReviewAddLine",
            "DiffChange:ReviewAddLine",
            "DiffText:ReviewAddText",
            filler,
          }, ",")
        end
      end,
    },
  },
  keys = {
    { "<leader>gv", "<cmd>DiffviewOpen<cr>", desc = "Review changes" },
    { "<leader>gV", "<cmd>DiffviewClose<cr>", desc = "Close review" },
    { "<leader>gH", "<cmd>DiffviewFileHistory %<cr>", desc = "File history" },
  },
}
