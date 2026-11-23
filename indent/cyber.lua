if vim.b.did_indent or vim.fn.has 'nvim-0.12' == 0 then
  return
end
vim.b.did_indent = 1

if require('cyber').config().indent then
  vim.bo.autoindent = true
  vim.bo.indentexpr = "v:lua.require'cyber.indent'.get()"
  vim.bo.indentkeys = '0),0],0},<:>,!^F,o,O'
  vim.b.undo_indent = 'setl ai< inde< indk<'
end
