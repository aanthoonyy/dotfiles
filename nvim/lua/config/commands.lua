-- Plain-word commands for things you do occasionally, so you don't have to
-- remember <leader> chords. Type them lowercase (:files, :grep, ...).
-- Most just press the existing LazyVim key for you, so they stay in sync with it.

local function press(keys)
  return function()
    local k = keys:gsub("<leader>", vim.g.mapleader or "\\")
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(k, true, false, true), "m", false)
  end
end

-- the repo's main branch: origin/HEAD if known, else main or master
local function default_branch()
  local head = vim.fn.systemlist("git symbolic-ref --short refs/remotes/origin/HEAD")[1]
  if vim.v.shell_error == 0 and head then
    return head
  end
  for _, b in ipairs({ "main", "master" }) do
    vim.fn.system({ "git", "rev-parse", "--verify", "--quiet", b })
    if vim.v.shell_error == 0 then
      return b
    end
  end
  return "main"
end

-- swap the whole editor to another project, restoring its last session
local previous_project

local function open_project(dir)
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.bo[b].modified then
      vim.notify("Save or discard your changes first", vim.log.levels.WARN)
      return
    end
  end
  local persistence = require("persistence")
  persistence.save()
  previous_project = vim.fn.getcwd()
  vim.lsp.stop_client(vim.lsp.get_clients())
  vim.cmd("silent! %bwipeout!")
  vim.cmd.cd(dir)
  persistence.load()
end

local function switch_project()
  local dirs = vim.fn.globpath(vim.fn.expand("~/Documents"), "*/", false, true)
  local names = vim.tbl_map(function(d)
    return vim.fn.fnamemodify(d, ":h:t")
  end, dirs)
  vim.ui.select(names, { prompt = "Project" }, function(name)
    if name then
      open_project(vim.fn.expand("~/Documents/" .. name))
    end
  end)
end

local function last_project()
  if previous_project then
    open_project(previous_project)
  else
    vim.notify("No previous project yet", vim.log.levels.INFO)
  end
end

vim.keymap.set("n", "<D-p>", switch_project, { desc = "Switch project" })

-- { lowercase name, Command, what it does, action }
local commands = {
  -- getting around
  { "project", "Project", "Switch to another ~/Documents project", switch_project },
  { "lastproject", "LastProject", "Jump back to the previous project", last_project },
  { "files", "Files", "Fuzzy-find a file", press("<leader><space>") },
  { "recent", "Recent", "Recently opened files", press("<leader>fr") },
  { "grep", "Grep", "Search text across the project", press("<leader>/") },
  { "symbols", "Symbols", "Jump to a function in this file", press("<leader>ss") },
  { "outline", "Outline", "Sidebar of this file's functions", press("<leader>cs") },
  { "explore", "ExploreOil", "Oil file browser", press("<leader>e") },
  { "pin", "Pin", "Pin this file (harpoon)", press("<leader>H") },
  { "pins", "Pins", "Show pinned files", press("<leader>h") },
  -- code
  { "refs", "Refs", "Everywhere this symbol is used", press("gr") },
  { "rename", "Rename", "Rename this symbol everywhere", press("<leader>cr") },
  { "fix", "Fix", "Code actions / quick fixes", press("<leader>ca") },
  { "errors", "Errors", "List all errors and warnings", press("<leader>xx") },
  -- git
  { "git", "Git", "Lazygit", press("<leader>gg") },
  { "blame", "Blame", "Full blame for this line", press("<leader>ghb") },
  { "filehistory", "FileHistory", "Every commit that touched this file", "DiffviewFileHistory %" },
  {
    "prreview",
    "PrReview",
    "Review the whole branch vs main, like a PR",
    function()
      vim.cmd("DiffviewOpen " .. default_branch() .. "...HEAD")
    end,
  },
  -- toggles
  { "format", "FormatToggle", "Format-on-save on/off", press("<leader>uf") },
  { "wrap", "Wrap", "Line wrap on/off", press("<leader>uw") },
  { "hints", "Hints", "Grey inlay hints on/off", press("<leader>uh") },
  { "dark", "Dark", "Dark background", "set background=dark" },
  { "light", "Light", "Light background", "set background=light" },
}

local function cheatsheet()
  local lines = {
    " Commands  (q to close)",
    "",
    "  REVIEW",
    "  :review        Review changes",
    "  :next / :prev  Next / previous change",
    "  :accept        Accept change, go to next",
    "  :reject        Reject change, go to next",
    "  :stage         Stage / unstage whole file",
    "  :discard       Throw away file's changes",
    "  :stageall      Stage every file",
    "  :unstageall    Unstage every file",
    "  :prreview      Review the whole branch vs main",
    "  :done          Close the review",
    "",
    "  EVERYTHING ELSE",
  }
  for _, c in ipairs(commands) do
    if c[1] ~= "prreview" and c[1] ~= "commands" then
      table.insert(lines, ("  :%-13s %s"):format(c[1], c[3]))
    end
  end
  table.insert(lines, "  :commands      This list")
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  local width = 0
  for _, l in ipairs(lines) do
    width = math.max(width, vim.fn.strdisplaywidth(l) + 2)
  end
  vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = #lines,
    row = math.floor((vim.o.lines - #lines) / 2),
    col = math.floor((vim.o.columns - width) / 2),
    style = "minimal",
    border = "rounded",
  })
  vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = buf })
  vim.keymap.set("n", "<esc>", "<cmd>close<cr>", { buffer = buf })
end

table.insert(commands, { "commands", "Cheatsheet", "This list", cheatsheet })

for _, c in ipairs(commands) do
  local name, cmd, desc, action = c[1], c[2], c[3], c[4]
  vim.api.nvim_create_user_command(cmd, action, { desc = desc })
  -- typing the lowercase word on its own runs the command
  vim.cmd(
    ("cnoreabbrev <expr> %s getcmdtype() ==# ':' && getcmdline() ==# '%s' ? '%s' : '%s'"):format(name, name, cmd, name)
  )
end
