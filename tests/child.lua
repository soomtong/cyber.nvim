-- Run by run.lua in a new Neovim: does a Cyber buffer get highlighting?
local root = vim.fs.dirname(vim.fs.dirname(vim.fs.abspath(debug.getinfo(1, 'S').source:sub(2))))
vim.cmd.edit(root .. '/tests/fixtures/account.cy')
local buf = vim.api.nvim_get_current_buf()
local ok = vim.wait(60000, function()
  return vim.treesitter.highlighter.active[buf] ~= nil
end, 50)
vim.cmd(ok and 'qall!' or 'cquit 1')
