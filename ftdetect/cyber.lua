--- True when the interpreter of a `#!` line is `cyber`. A path that only has the
--- word in it (`#!/opt/cyber/bin/python`) is not one.
---@param line string
local function is_cyber_shebang(line)
  local rest = line:match '^#!%s*(.*)'
  if not rest then
    return false
  end
  local words = vim.split(rest, '%s+', { trimempty = true })
  local name = words[1] and vim.fs.basename(words[1])
  if name == 'env' then
    -- Skip the options of env and `NAME=value`.
    for i = 2, #words do
      if not words[i]:find '^%-' and not words[i]:find '=' then
        name = vim.fs.basename(words[i])
        break
      end
    end
  end
  return name == 'cyber'
end

vim.filetype.add {
  extension = { cy = 'cyber' },
  pattern = {
    -- Scripts without the extension: `#!/usr/bin/env cyber`.
    ['.*'] = {
      function(_, bufnr)
        if is_cyber_shebang(vim.api.nvim_buf_get_lines(bufnr, 0, 1, false)[1] or '') then
          return 'cyber'
        end
      end,
      { priority = -math.huge },
    },
  },
}
