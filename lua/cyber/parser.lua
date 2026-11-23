--- Builds the tree-sitter parser from the grammar in `grammar/`.
--- `parser.c` is about 12 MB and is not committed, so it is generated here.
local M = {}

local uv = vim.uv

local root = vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(debug.getinfo(1, 'S').source:sub(2))))
local sources = { 'grammar.js', 'tree-sitter.json', 'src/scanner.c' }

local building = false
---@type fun(ok: boolean)[]
local waiting = {}
--- Revision whose build or load failed in this session. It is not built again by itself.
---@type string?
local failed_revision

function M.grammar_dir()
  return root .. '/grammar'
end

--- The parser is kept out of `site/parser`, where nvim-treesitter installs.
function M.install_dir()
  return vim.fn.stdpath 'data' .. '/cyber.nvim'
end

function M.path()
  return M.install_dir() .. '/cyber.so'
end

local function stamp_path()
  return M.install_dir() .. '/cyber.rev'
end

---@param path string
---@return string?
local function read(path)
  local f = io.open(path, 'rb')
  if not f then
    return nil
  end
  local data = f:read '*a'
  f:close()
  return data
end

--- Hash of the grammar sources. The built parser is stamped with it.
---@return string
function M.revision()
  local parts = {}
  for _, name in ipairs(sources) do
    parts[#parts + 1] = read(M.grammar_dir() .. '/' .. name) or ''
  end
  return vim.fn.sha256(table.concat(parts, '\0'))
end

---@return 'ok'|'missing'|'outdated'
function M.status()
  if not uv.fs_stat(M.path()) then
    return 'missing'
  end
  local stamp = read(stamp_path())
  return stamp and vim.trim(stamp) == M.revision() and 'ok' or 'outdated'
end

--- Registers the built parser. False when it is missing, older than the grammar,
--- or when Neovim cannot load the file. The second value is the reason.
---@return boolean, string?
function M.load()
  local status = M.status()
  if status ~= 'ok' then
    return false, 'parser is ' .. status
  end
  local ok, added, err = pcall(vim.treesitter.language.add, 'cyber', { path = M.path() })
  if ok and added == true then
    return true
  end
  return false, tostring(ok and err or added)
end

---@param msg string
---@param level? integer
local function notify(msg, level)
  vim.schedule(function()
    vim.notify('cyber.nvim: ' .. msg, level or vim.log.levels.INFO)
  end)
end

---@param build? string Build directory to remove.
---@param err? string
---@param quiet? boolean
local function finish(build, err, quiet)
  if build then
    vim.schedule(function()
      vim.fn.delete(build, 'rf')
    end)
  end
  local callbacks = waiting
  waiting = {}
  vim.schedule(function()
    local loaded = false
    if not err then
      loaded, err = M.load()
    end
    building = false
    if loaded then
      failed_revision = nil
      if not quiet then
        vim.notify 'cyber.nvim: parser built'
      end
    else
      failed_revision = M.revision()
      vim.notify(
        'cyber.nvim: parser build failed. ' .. (err or '') .. '\nSee :checkhealth cyber. Retry with :CyberInstallParser!',
        vim.log.levels.ERROR
      )
    end
    for _, cb in ipairs(callbacks) do
      cb(loaded)
    end
  end)
end

---@param cmd string[]
---@param cwd string
---@param quiet? boolean
---@param next fun()
local function run(cmd, cwd, quiet, next)
  local ok, err = pcall(vim.system, cmd, { cwd = cwd, text = true }, function(res)
    if res.code ~= 0 then
      local out = vim.trim((res.stderr or '') .. (res.stdout or ''))
      return finish(cwd, table.concat(cmd, ' ') .. '\n' .. out, quiet)
    end
    local ran, failure = pcall(next)
    if not ran then
      finish(cwd, tostring(failure), quiet)
    end
  end)
  if not ok then
    finish(cwd, tostring(err), quiet)
  end
end

--- Builds the parser in the background.
--- `auto` is a build that a buffer asked for: it is quiet and a revision that failed
--- once in this session is not tried again.
---@param opts? { force?: boolean, quiet?: boolean, auto?: boolean, on_done?: fun(ok: boolean) }
function M.install(opts)
  opts = opts or {}
  local quiet = opts.quiet or opts.auto
  local done = opts.on_done or function() end

  if building then
    waiting[#waiting + 1] = done
    if not quiet then
      notify 'a parser build is already running'
    end
    return
  end

  -- A parser with the right stamp that does not load (other machine, other ABI) is built again.
  if not opts.force and M.load() then
    if not quiet then
      notify 'parser is up to date'
    end
    return done(true)
  end

  if opts.auto and failed_revision == M.revision() then
    return done(false)
  end

  if vim.fn.executable 'tree-sitter' == 0 then
    failed_revision = M.revision()
    notify(
      'the tree-sitter CLI is not in PATH, the parser was not built. See :checkhealth cyber',
      quiet and vim.log.levels.WARN or vim.log.levels.ERROR
    )
    return done(false)
  end

  building = true
  waiting[#waiting + 1] = done

  -- Built next to the result, so the rename stays on one filesystem. One directory
  -- for each process, so two Neovim instances do not build over each other.
  local build = ('%s/build-%d'):format(M.install_dir(), uv.os_getpid())
  local revision = M.revision()
  local prepared, failure = pcall(function()
    vim.fn.delete(build, 'rf')
    vim.fn.mkdir(build .. '/src', 'p')
    for _, name in ipairs(sources) do
      assert(uv.fs_copyfile(M.grammar_dir() .. '/' .. name, build .. '/' .. name))
    end
  end)
  if not prepared then
    return finish(build, tostring(failure), quiet)
  end

  local generate = { 'tree-sitter', 'generate' }
  if vim.fn.executable 'node' == 0 then
    -- tree-sitter 0.26 and later can run grammar.js without Node.
    vim.list_extend(generate, { '--js-runtime', 'native' })
  end
  local out = build .. '/cyber.so'

  if not quiet then
    notify 'building the parser'
  end
  run(generate, build, quiet, function()
    run({ 'tree-sitter', 'build', '-o', out }, build, quiet, function()
      -- Rename, so a parser that Neovim has mapped is not written over.
      assert(uv.fs_rename(out, M.path()))
      local f = assert(io.open(stamp_path(), 'w'))
      f:write(revision, '\n')
      f:close()
      finish(build, nil, quiet)
    end)
  end)
end

--- Builds and waits. For scripts and tests.
---@param timeout_ms? integer
---@return boolean
function M.install_sync(timeout_ms)
  local result
  M.install { force = true, quiet = true, on_done = function(ok)
    result = ok
  end }
  vim.wait(timeout_ms or 120000, function()
    return result ~= nil
  end, 50)
  return result == true
end

return M
