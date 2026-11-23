local M = {}

--- Removes a trailing `--` comment and trailing spaces. Quotes are skipped.
--- The second value is the number of brackets the line leaves open.
---@param line string
---@return string, integer
local function code(line)
  local quote
  local depth = 0
  local i = 1
  while i <= #line do
    local c = line:sub(i, i)
    if quote then
      if c == '\\' then
        i = i + 1
      elseif c == quote then
        quote = nil
      end
    elseif c == "'" or c == '"' or c == '`' then
      quote = c
    elseif c == '-' and line:sub(i + 1, i + 1) == '-' then
      line = line:sub(1, i - 1)
      break
    elseif c == '(' or c == '[' or c == '{' then
      depth = depth + 1
    elseif c == ')' or c == ']' or c == '}' then
      depth = depth - 1
    end
    i = i + 1
  end
  return (line:gsub('%s+$', '')), depth
end

---@param text string
---@param word string
local function starts_with(text, word)
  return text:find('^%s*' .. word .. '%f[^%w_]') ~= nil
end

--- The indent of line `lnum` from the lines above it. -1 keeps the current indent.
---@param lnum integer
---@return integer
function M.of(lnum)
  local prev_lnum = vim.fn.prevnonblank(lnum - 1)
  if prev_lnum == 0 then
    return 0
  end
  local sw = vim.fn.shiftwidth()
  local base = vim.fn.indent(prev_lnum)
  local prev, depth = code(vim.fn.getline(prev_lnum))
  local cur = vim.fn.getline(lnum)
  local cur_indent = vim.fn.indent(lnum)
  local opens = prev:find '[:%(%[{]$' ~= nil
  -- A line that was just opened has no indent of its own to keep.
  local typed = cur:find '%S' ~= nil

  if cur:find '^%s*[%)%]}]' then
    return opens and base or math.max(base - sw, 0)
  end

  -- `else` and `case` close the block above. A line the user already moved left is kept.
  if starts_with(cur, 'else') or starts_with(cur, '#else') or starts_with(cur, 'case') then
    local want
    if opens then
      return starts_with(cur, 'case') and base + sw or base
    elseif starts_with(prev, 'case') and starts_with(cur, 'case') then
      want = base -- one line case
    elseif not starts_with(cur, 'case') and (starts_with(prev, 'if') or starts_with(prev, 'else')) then
      want = base -- one line body
    else
      want = math.max(base - sw, 0)
    end
    return cur_indent <= want and -1 or want
  end

  if opens then
    return base + sw
  end

  -- The statement goes on in the next line: `return foo(a,`.
  if depth > 0 or prev:find ',$' then
    return -1
  end

  for _, word in ipairs { 'return', 'break', 'continue', 'pass' } do
    if starts_with(prev, word) then
      local want = math.max(base - sw, 0)
      return (typed and cur_indent <= want) and -1 or want
    end
  end

  return -1
end

--- 'indentexpr'
function M.get()
  return M.of(vim.v.lnum)
end

return M
