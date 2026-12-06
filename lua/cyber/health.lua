local M = {}

local health = vim.health

-- The oldest `cyber-lsp` that knows the syntax and the code actions this plugin describes.
-- Raise it with a sync that brings syntax or server features of a newer release.
M.min_lsp_version = '0.5.10'

---@param cmd string[]
---@return string?
local function output(cmd)
  local ok, job = pcall(vim.system, cmd, { text = true })
  if not ok then
    return nil
  end
  local res = job:wait(5000)
  if res.code ~= 0 then
    return nil
  end
  return vim.split(vim.trim(res.stdout .. res.stderr), '\n')[1]
end

--- `Cyber 0.5.6 build-152-05f6e8e` and `Cyber 0.5.6-DEV build-0-local` give `0.5.6`.
--- A dev build carries the version of the last release, so `-DEV` is not older than it.
---@param line string
---@return string?
function M.parse_version(line)
  local major, minor, patch = line:match 'Cyber (%d+)%.(%d+)%.(%d+)'
  if not major then
    return nil
  end
  return ('%d.%d.%d'):format(major, minor, patch)
end

function M.check()
  local cyber = require 'cyber'
  local parser = require 'cyber.parser'
  local cfg = cyber.config()

  health.start 'cyber.nvim'
  if vim.fn.has 'nvim-0.12' == 1 then
    health.ok('Neovim ' .. tostring(vim.version()))
  else
    health.error ('Neovim 0.12 or later is required, this is ' .. tostring(vim.version()))
  end
  if vim.fn.executable 'cyber' == 1 then
    health.ok('cyber: ' .. (output { 'cyber', 'version' } or 'found'))
  else
    health.info 'cyber is not in PATH (only needed to run programs)'
  end

  health.start 'cyber.nvim: language server'
  if not cfg.lsp then
    health.info 'disabled (`lsp = false`)'
  else
    local exe = cyber.lsp_executable()
    if not exe then
      health.info '`cmd` is a function, not checked'
    elseif vim.fn.executable(exe) == 1 then
      local line = output { exe, '--version' }
      local version = line and M.parse_version(line)
      if version and vim.version.lt(version, M.min_lsp_version) then
        health.warn(('%s: %s, older than %s'):format(exe, line, M.min_lsp_version), {
          'Some syntax is reported as an error and some code actions are missing.',
          'Install a newer release of https://github.com/soomtong/cyber or run `zig build lsp` there.',
        })
      else
        health.ok(exe .. ': ' .. (line or 'found'))
      end
    else
      health.warn(exe .. ' is not in PATH, the server is not started', {
        'Install a release of https://github.com/soomtong/cyber or run `zig build lsp` there.',
        "Or set the path: vim.lsp.config('cyber', { cmd = { '/path/to/cyber-lsp' } })",
      })
    end
  end

  health.start 'cyber.nvim: tree-sitter parser'
  if not cfg.highlight then
    health.info 'disabled (`highlight = false`)'
    return
  end
  local status = parser.status()
  local loaded, load_err = parser.load()
  if loaded then
    health.ok('parser: ' .. parser.path())
  elseif status == 'ok' then
    health.error('parser does not load: ' .. tostring(load_err), { 'Run :CyberInstallParser!' })
  else
    health.warn('parser is ' .. status, { 'Run :CyberInstallParser' })
  end
  if vim.fn.executable 'tree-sitter' == 1 then
    health.ok('tree-sitter CLI: ' .. (output { 'tree-sitter', '--version' } or 'found'))
  else
    health.warn('the tree-sitter CLI is not in PATH, the parser cannot be built', {
      'Install it, for example `brew install tree-sitter-cli`. Version 0.25 or later.',
    })
  end
  if vim.fn.executable 'node' == 0 then
    health.info 'node is not in PATH, `tree-sitter generate` runs with `--js-runtime native` (CLI 0.26 or later)'
  end
  -- `CC` can carry arguments: `ccache cc`.
  local cc = vim.split(vim.env.CC or 'cc', '%s+', { trimempty = true })[1] or 'cc'
  if vim.fn.executable(cc) == 0 then
    health.warn 'no C compiler (`cc`) in PATH, the parser cannot be built'
  end

  -- Queries are looked up in 'runtimepath'. An older copy placed before this plugin
  -- (for example one that nvim-treesitter installed) is used instead of ours.
  for _, name in ipairs { 'highlights', 'indents', 'locals' } do
    -- A file that starts with `; extends` adds to the base query, it does not replace it.
    local files = vim.tbl_filter(function(file)
      local first = (vim.fn.readfile(file, '', 1)[1] or ''):lower()
      return not first:find '^;+%s*extends'
    end, vim.api.nvim_get_runtime_file('queries/cyber/' .. name .. '.scm', true))
    local ours = vim.fs.normalize(parser.grammar_dir() .. '/../queries/cyber/' .. name .. '.scm')
    if #files == 0 then
      health.error(name .. '.scm is not in runtimepath')
    elseif vim.fs.normalize(files[1]) ~= ours then
      health.warn(name .. '.scm of another directory is used: ' .. files[1], {
        'Remove it, for example with `:TSUninstall cyber`, so that the queries match the parser.',
      })
    end
  end
  if loaded then
    local ok, err = pcall(vim.treesitter.query.get, 'cyber', 'highlights')
    if ok then
      health.ok 'queries load with the parser'
    else
      health.error('highlights.scm does not load: ' .. tostring(err))
    end
  end
end

return M
