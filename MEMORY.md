# MEMORY

- [플러그인 구성](docs/decisions/project_layout.md) — 문법과 쿼리는 soomtong/cyber `exts/tree-sitter`의 복사본(`task sync`로만 갱신), 파서는 플러그인이 직접 빌드해 `stdpath('data')/cyber.nvim`에 둠, LSP는 `lsp/cyber.lua`, 옵션은 `vim.g.cyber`
