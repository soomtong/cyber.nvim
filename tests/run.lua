-- Run with `task test`. Exits with 1 when a check fails.
local root = vim.fs.dirname(vim.fs.dirname(vim.fs.abspath(debug.getinfo(1, 'S').source:sub(2))))
local failed = 0

local function check(name, ok, detail)
  if ok then
    print('ok    ' .. name)
  else
    failed = failed + 1
    print('FAIL  ' .. name .. (detail and ('\n      ' .. tostring(detail)) or ''))
  end
end

local function eq(name, got, want)
  check(name, vim.deep_equal(got, want), ('got %s, want %s'):format(vim.inspect(got), vim.inspect(want)))
end

local function test(name, fn)
  local ok, err = xpcall(fn, debug.traceback)
  if not ok then
    check(name, false, err)
  end
end

local parser = require 'cyber.parser'

test('filetype', function()
  vim.cmd.edit(root .. '/tests/fixtures/account.cy')
  eq('filetype of .cy', vim.bo.filetype, 'cyber')
  eq('commentstring', vim.bo.commentstring, '-- %s')
  eq('shiftwidth', vim.bo.shiftwidth, 4)

  local script = vim.fn.tempname()
  vim.fn.writefile({ '#!/usr/bin/env cyber', "print('hi')" }, script)
  vim.cmd.edit(script)
  eq('filetype of a shebang script', vim.bo.filetype, 'cyber')
  vim.cmd.bwipeout()

  -- Only the interpreter counts, not a word of its path.
  for _, line in ipairs {
    '#!/home/cyber/.venv/bin/python',
    '#!/opt/cyber/bin/bash',
    '#!/usr/bin/env cyber-lsp',
  } do
    local other = vim.fn.tempname()
    vim.fn.writefile({ line, '' }, other)
    vim.cmd.edit(other)
    check('not cyber: ' .. line, vim.bo.filetype ~= 'cyber', vim.bo.filetype)
    vim.cmd.bwipeout()
  end
  local with_env = vim.fn.tempname()
  vim.fn.writefile({ '#!/usr/bin/env -S A=1 cyber -v', '' }, with_env)
  vim.cmd.edit(with_env)
  eq('filetype of an env shebang with options', vim.bo.filetype, 'cyber')
  vim.cmd.bwipeout()
end)

test('parser', function()
  -- The first Cyber buffer started the build.
  local buf = vim.fn.bufnr(root .. '/tests/fixtures/account.cy')
  vim.api.nvim_set_current_buf(buf)
  check('parser is built on the first buffer', vim.wait(120000, function()
    return vim.treesitter.highlighter.active[buf] ~= nil
  end, 50), 'status: ' .. parser.status())
  eq('parser status', parser.status(), 'ok')

  local tree = vim.treesitter.get_parser(buf, 'cyber'):parse()[1]
  check('fixture parses without an error node', not tree:root():has_error())

  local function captures(row, col)
    return vim.tbl_map(function(c)
      return c.capture
    end, vim.treesitter.get_captures_at_pos(buf, row, col))
  end
  eq('capture of `type`', captures(0, 0), { 'keyword.type' })
  check('capture of a string', vim.list_contains(captures(19, 14), 'string'))
  check('capture of a comment', vim.list_contains(captures(24, 0), 'comment'))

  for _, name in ipairs { 'highlights', 'indents', 'locals' } do
    local ok, err = pcall(vim.treesitter.query.get, 'cyber', name)
    check(name .. '.scm loads', ok, err)
  end

  -- A second build replaces the file and keeps the status.
  check('rebuild', parser.install_sync())
  eq('parser status after the rebuild', parser.status(), 'ok')
end)

test('indent', function()
  vim.cmd.enew()
  vim.bo.filetype = 'cyber'
  local indent = require 'cyber.indent'
  local function of(lines)
    vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
    return indent.of(#lines)
  end
  eq('after a block opener', of { 'fn foo():', '' }, 4)
  eq('opener with a comment', of { 'if a: -- why', '' }, 4)
  eq('`--` inside a string is not a comment', of { "x := '--:'", '' }, -1)
  eq('after return', of { 'fn foo():', '    return 1', '' }, 0)
  eq('plain line keeps the indent', of { 'fn foo():', '    a := 1', '' }, -1)
  eq('else leaves the body', of { 'if a:', '    b()', '    else:' }, 0)
  eq('else already placed', of { '    if a:', '        b()', '    else:' }, -1)
  eq('first case', of { 'switch a:', 'case 1:' }, 4)
  eq('case after a body', of { '    case 1:', '        b()', '        case 2:' }, 4)
  eq('case after a one line case', of { '    case 1: b()', '    case 2: c()' }, -1)
  eq('closing bracket', of { 'foo(', '    a,', '    )' }, 0)
  eq('open bracket', of { 'a := [', '' }, 4)
  eq('return that goes on', of { 'fn f():', '    return foo(a,', '' }, -1)
  eq('return with closed brackets', of { 'fn f():', '    return foo(a)', '' }, 0)
  eq('case after a one line if', of { '    case 1:', '        if x: y()', '        case 2:' }, 4)
  eq('else after a one line if', of { '    if x: y()', '    else: z()' }, -1)

  -- Typed in insert mode.
  vim.api.nvim_buf_set_lines(0, 0, -1, false, {})
  vim.cmd 'normal! ifn foo(a int) -> int:\rif a > 1:\rreturn 1\relse:\rreturn 2\rprint(1)'
  eq('typed text', vim.api.nvim_buf_get_lines(0, 0, -1, false), {
    'fn foo(a int) -> int:',
    '    if a > 1:',
    '        return 1',
    '    else:',
    '        return 2',
    '    print(1)',
  })
  vim.api.nvim_buf_set_lines(0, 0, -1, false, {})
  vim.cmd 'normal! ifn f():\rreturn foo(a,\rb)'
  eq('typed return over two lines', vim.api.nvim_buf_get_lines(0, 0, -1, false), {
    'fn f():',
    '    return foo(a,',
    '    b)',
  })
  vim.cmd 'bwipeout!'
end)

test('language server', function()
  if vim.fn.executable 'cyber-lsp' == 0 then
    print 'skip  language server (cyber-lsp is not in PATH)'
    return
  end
  local file = vim.fn.tempname() .. '.cy'
  vim.fn.writefile({ 'a := 1', 'print(b)' }, file)
  vim.cmd.edit(file)
  local buf = vim.api.nvim_get_current_buf()
  check('cyber-lsp attaches', vim.wait(10000, function()
    return #vim.lsp.get_clients { bufnr = buf, name = 'cyber' } > 0
  end, 50))
  check('diagnostics arrive', vim.wait(10000, function()
    return #vim.diagnostic.get(buf) > 0
  end, 50))
  local diag = vim.diagnostic.get(buf)[1]
  eq('diagnostic line', diag and diag.lnum, 1)
  print ''

  -- A buffer opened after the server was enabled.
  vim.cmd.edit(root .. '/tests/fixtures/account.cy')
  local second = vim.api.nvim_get_current_buf()
  check('cyber-lsp attaches to a second buffer', vim.wait(10000, function()
    return #vim.lsp.get_clients { bufnr = second, name = 'cyber' } > 0
  end, 50))
end)

test('language server stays off', function()
  if vim.fn.executable 'cyber-lsp' == 0 then
    return
  end
  vim.lsp.enable('cyber', false)
  local file = vim.fn.tempname() .. '.cy'
  vim.fn.writefile({ 'a := 1' }, file)
  vim.cmd.edit(file)
  check('a new buffer does not enable the server again', not vim.lsp.is_enabled 'cyber')
  vim.cmd.bwipeout()
end)

test('filetype change', function()
  vim.cmd.edit(root .. '/tests/fixtures/account.cy')
  local buf = vim.api.nvim_get_current_buf()
  check('highlighter is active', vim.treesitter.highlighter.active[buf] ~= nil)
  vim.bo.filetype = 'text'
  check('highlighter stops with the filetype', vim.treesitter.highlighter.active[buf] == nil)
  vim.bo.filetype = 'cyber'
  check('highlighter starts again', vim.treesitter.highlighter.active[buf] ~= nil)
end)

test('failed build', function()
  -- A tree-sitter that always fails, and no parser.
  local bin = vim.fn.tempname()
  vim.fn.mkdir(bin)
  vim.fn.writefile({ '#!/bin/sh', 'echo broken >&2', 'exit 1' }, bin .. '/tree-sitter')
  vim.fn.setfperm(bin .. '/tree-sitter', 'rwxr-xr-x')
  local path = vim.env.PATH
  vim.env.PATH = bin .. ':' .. path
  vim.fn.delete(parser.path())

  local errors = 0
  local notify = vim.notify
  vim.notify = function(msg, level)
    if level == vim.log.levels.ERROR and msg:find 'parser build failed' then
      errors = errors + 1
    end
  end
  for i = 1, 3 do
    local file = ('%s-%d.cy'):format(vim.fn.tempname(), i)
    vim.fn.writefile({ 'a := 1' }, file)
    vim.cmd.edit(file)
    vim.wait(1500, function()
      return false
    end, 50)
  end
  vim.notify = notify
  vim.env.PATH = path
  eq('a failing build is tried once', errors, 1)
  check('no build directory is left', #vim.fn.glob(parser.install_dir() .. '/build-*', false, true) == 0)
  check('build after the failure', parser.install_sync())
end)

test('broken parser file', function()
  -- The stamp says ok, the file does not load. A new Neovim builds it again.
  vim.fn.writefile({ 'not a library' }, parser.path())
  eq('status only looks at the stamp', parser.status(), 'ok')
  local res = vim
    .system({ vim.v.progpath, '--headless', '-u', root .. '/tests/init.lua', '-c', 'luafile ' .. root .. '/tests/child.lua', '-c', 'cquit 1' })
    :wait(90000)
  eq('a new Neovim rebuilds and highlights', res.code, 0)
end)

-- Runs `:checkhealth cyber` with a `cyber-lsp` that prints `version`, returns the lines
-- with an error or a warning.
local function health_problems(version)
  local bin = vim.fn.tempname()
  vim.fn.mkdir(bin)
  vim.fn.writefile({ '#!/bin/sh', ('echo "cyber-lsp %s" >&2'):format(version) }, bin .. '/cyber-lsp')
  vim.fn.setfperm(bin .. '/cyber-lsp', 'rwxr-xr-x')
  local path = vim.env.PATH
  vim.env.PATH = bin .. ':' .. path
  vim.cmd 'checkhealth cyber'
  -- Neovim 0.13 runs the checks asynchronously and sets the filetype when they are done.
  -- PATH stays changed until then, as the check looks up `cyber-lsp` while it runs.
  local done = vim.wait(30000, function()
    return vim.bo.filetype == 'checkhealth'
  end)
  vim.env.PATH = path
  check('checkhealth finishes', done, 'timed out')
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  vim.cmd.bwipeout()
  return vim.tbl_filter(function(line)
    return line:find 'ERROR' or line:find 'WARNING'
  end, lines)
end

test('health', function()
  local health = require 'cyber.health'
  eq('release version', health.parse_version 'cyber-lsp Cyber 0.5.6 build-152-05f6e8e', '0.5.6')
  eq('dev version', health.parse_version 'cyber-lsp Cyber 0.5.6-DEV build-0-local', '0.5.6')
  eq('no version', health.parse_version 'cyber-lsp', nil)

  local min = health.min_lsp_version
  eq('checkhealth has no error or warning', health_problems(('Cyber %s build-1-abc'):format(min)), {})
  eq('a dev build of the oldest version is new enough', health_problems(('Cyber %s-DEV build-0-local'):format(min)), {})
  local old = health_problems 'Cyber 0.4.0 build-1-abc'
  check('an older cyber-lsp is a warning', #old == 1 and old[1]:find('older than ' .. min, 1, true), vim.inspect(old))
end)

print(failed == 0 and 'all checks passed' or (failed .. ' checks failed'))
vim.cmd(failed == 0 and 'qall!' or 'cquit 1')
