if vim.b.did_ftplugin or vim.fn.has 'nvim-0.12' == 0 then
  return
end
vim.b.did_ftplugin = 1

-- `cyber fmt` writes four spaces.
vim.bo.expandtab = true
vim.bo.shiftwidth = 4
vim.bo.softtabstop = 4
vim.bo.tabstop = 4

vim.bo.commentstring = '-- %s'
vim.bo.comments = ':--'
vim.bo.suffixesadd = '.cy'
vim.opt_local.formatoptions:remove 't'
vim.opt_local.formatoptions:append 'croql'

-- Stop the highlighter too, or it stays when the filetype changes.
vim.b.undo_ftplugin = 'setl et< sw< sts< ts< cms< com< sua< fo< | call v:lua.vim.treesitter.stop()'

require('cyber').attach(vim.api.nvim_get_current_buf())
