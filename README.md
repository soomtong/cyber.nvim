# cyber.nvim

Neovim support for [Cyber](https://github.com/soomtong/cyber) 0.5 (the `soomtong/cyber` fork).

- Filetype `cyber` for `*.cy` and for scripts that start with `#!/usr/bin/env cyber`
- `cyber-lsp` through the built in LSP client: diagnostics, completion, hover, definition,
  references, rename, formatting, symbols, folding, semantic tokens, inlay hints and code actions
- Tree-sitter highlighting. The grammar is in this repository and the parser is built on
  your machine. nvim-treesitter is not needed.
- Indent, `commentstring` and four space tabs as `cyber fmt` writes them
- `:checkhealth cyber`

This is not [instance-id/nvim-cyber](https://github.com/instance-id/nvim-cyber). That plugin
targets the 2023 syntax of the original Cyber.

## Requirements

| What | For |
| --- | --- |
| Neovim 0.12 or later (tested with 0.12.6) | Older versions are not supported. |
| `cyber-lsp` in `PATH` | Language server. It is in the release bundles of `soomtong/cyber`, or build it with `zig build lsp`. |
| `tree-sitter` CLI 0.25 or later and a C compiler | Building the parser |
| Node.js | `tree-sitter generate`. Without it CLI 0.26 or later is used with its own runtime. |

Each part is optional. Without `cyber-lsp` the server is not started. Without the
`tree-sitter` CLI a small regex syntax file is used.

## Install

lazy.nvim:

```lua
{ 'soomtong/cyber.nvim', ft = 'cyber' }
```

`vim.pack`:

```lua
vim.pack.add { 'https://github.com/soomtong/cyber.nvim' }
```

No `setup` call is needed. The parser is built in the background when the first Cyber
buffer opens (about two seconds) and again when an update of the plugin changes the grammar.

## Options

Set `vim.g.cyber` before the plugin loads, or call `require('cyber').setup` with the same
table. These are the defaults.

```lua
vim.g.cyber = {
  lsp = true,        -- start cyber-lsp
  highlight = true,  -- start tree-sitter highlighting
  indent = true,     -- set 'indentexpr'
  parser = {
    auto_install = true,  -- build the parser when it is missing or older than the grammar
  },
}
```

The server is a normal `vim.lsp.config` entry named `cyber`. Change it the usual way:

```lua
vim.lsp.config('cyber', { cmd = { '/path/to/cyber-lsp' } })
```

Completion comes from your completion plugin. Without one, turn on the built in completion:

```lua
vim.api.nvim_create_autocmd('LspAttach', {
  callback = function(args)
    local client = assert(vim.lsp.get_client_by_id(args.data.client_id))
    if client.name == 'cyber' then
      vim.lsp.completion.enable(true, client.id, args.buf, { autotrigger = true })
    end
  end,
})
```

Code actions are the quick fixes of the server. Neovim maps `gra` to `vim.lsp.buf.code_action()`.
With the cursor on the diagnostic:

| Diagnostic | Code action |
| --- | --- |
| A `switch` on an enum, a choice or an error set misses cases | Adds a `case` for each after the last case, with `panic('TODO')` |
| A misspelled member or error name (`Did you mean ...?`) | Writes the name |
| An `else` of a `switch` on an error set takes three names or fewer (hint) | Turns `else` into `case .A, .B`, the names it takes |
| A local or a `use` is never used | Prefixes the name with `_`, or removes the `use` |

Hints are shown like other diagnostics. To hide the hints of every server, raise the severity:

```lua
vim.diagnostic.config({ severity = { min = vim.diagnostic.severity.INFO } })
```

Folding with the ranges of the server:

```lua
vim.api.nvim_create_autocmd('FileType', {
  pattern = 'cyber',
  callback = function()
    vim.wo[0][0].foldmethod = 'expr'
    vim.wo[0][0].foldexpr = 'v:lua.vim.lsp.foldexpr()'
  end,
})
```

## Commands

| Command | Does |
| --- | --- |
| `:CyberInstallParser` | Builds the parser if it is missing or old. |
| `:CyberInstallParser!` | Builds it again. |
| `:checkhealth cyber` | Checks the server, the parser and the build tools. Warns when `cyber-lsp` is older than the release this plugin follows (0.5.10). |

The parser is written to `stdpath('data')/cyber.nvim/cyber.so`.

## Moving from the nvim-treesitter setup

If you registered the grammar with nvim-treesitter, as the Cyber repository described
before this plugin, remove that setup. Its copy of the queries is found before the copy of this plugin and
may not match the parser.

1. Run `:TSUninstall cyber`.
2. Remove `cyber` from `ensure_installed` and remove the `TSUpdate` autocmd.
3. Remove your `vim.filetype.add`, the `commentstring` autocmd and `vim.lsp.config('cyber', ...)`.
   `vim.lsp.enable 'cyber'` can stay or go.

`:checkhealth cyber` warns when another `queries/cyber` directory is in use.

## Development

The grammar and the queries are copied from `exts/tree-sitter` of `soomtong/cyber`.
`grammar/SOURCE` names the commit. Do not edit them here.

```sh
task sync -- ~/path/to/cyber   # copy the grammar and the queries, then run the tests
task test                      # headless Neovim with its own data directory
```

## License

MIT. The grammar in `grammar/` has its own notice in `grammar/LICENSE`.
