-- Minimal config for the tests. The data and cache directories are set by the Taskfile.
local root = vim.fs.dirname(vim.fs.dirname(vim.fs.abspath(debug.getinfo(1, 'S').source:sub(2))))
vim.opt.rtp:prepend(root)
vim.o.swapfile = false
