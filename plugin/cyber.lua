if vim.g.loaded_cyber then
  return
end
vim.g.loaded_cyber = 1

if vim.fn.has 'nvim-0.12' == 0 then
  vim.notify('cyber.nvim: Neovim 0.12 or later is required', vim.log.levels.WARN)
  return
end

vim.api.nvim_create_user_command('CyberInstallParser', function(args)
  require('cyber.parser').install { force = args.bang }
end, { bang = true, desc = 'Build the Cyber tree-sitter parser. With ! build it again.' })
