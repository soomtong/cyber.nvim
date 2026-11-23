local M = {}

---@class cyber.Config
---@field lsp boolean Start `cyber-lsp` for Cyber buffers.
---@field highlight boolean Start tree-sitter highlighting.
---@field indent boolean Set 'indentexpr'.
---@field parser { auto_install: boolean } Build the parser when it is missing or old.
local defaults = {
  lsp = true,
  highlight = true,
  indent = true,
  parser = { auto_install = true },
}

---@return cyber.Config
function M.config()
  return vim.tbl_deep_extend('force', defaults, vim.g.cyber or {})
end

--- Optional. The plugin works without it. Same as setting `vim.g.cyber`.
---@param opts? cyber.Config
function M.setup(opts)
  vim.g.cyber = vim.tbl_deep_extend('force', vim.g.cyber or {}, opts or {})
  if not M.config().lsp and vim.lsp.is_enabled 'cyber' then
    vim.lsp.enable('cyber', false)
  end
end

--- The command of the server, or nil when it is not a plain executable name.
---@return string?
function M.lsp_executable()
  local cmd = (vim.lsp.config.cyber or {}).cmd
  return type(cmd) == 'table' and cmd[1] or nil
end

-- Enabled once. A user who turns the server off afterwards keeps it off.
local lsp_enabled = false

local function enable_lsp()
  if lsp_enabled or vim.lsp.is_enabled 'cyber' then
    lsp_enabled = true
    return
  end
  -- A missing server would raise an error on every buffer. `:checkhealth cyber` reports it.
  local exe = M.lsp_executable()
  if exe and vim.fn.executable(exe) == 0 then
    return
  end
  lsp_enabled = true
  vim.lsp.enable 'cyber'
end

---@param buf integer
local function start_highlight(buf)
  if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == 'cyber' then
    pcall(vim.treesitter.start, buf, 'cyber')
  end
end

--- Called by the ftplugin for each Cyber buffer.
---@param buf integer
function M.attach(buf)
  local cfg = M.config()
  if cfg.lsp then
    enable_lsp()
  end
  if cfg.highlight then
    local parser = require 'cyber.parser'
    if parser.load() then
      start_highlight(buf)
    elseif cfg.parser.auto_install then
      -- Regex syntax is used until the build ends.
      parser.install {
        auto = true,
        on_done = function(ok)
          if ok then
            start_highlight(buf)
          end
        end,
      }
    end
  end
end

return M
