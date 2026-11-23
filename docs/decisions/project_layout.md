# 플러그인 구성

작성일 2026-11-23.

## 배경

Cyber 지원이 NvChad 설정 네 곳(`options.lua`의 filetype, `autocmds.lua`의 `commentstring`, `lspconfig.lua`의
`cyber-lsp`, `plugins/init.lua`의 nvim-treesitter 파서 등록)에 흩어져 있었다. instance-id/nvim-cyber는 2023년
문법용이고 남의 저장소라 쓰지 않는다.

## 결정

- 문법(`grammar.js`, `src/scanner.c`, `tree-sitter.json`)과 쿼리를 이 저장소에 복사해 둔다. 원본은
  soomtong/cyber의 `exts/tree-sitter`이고 `scripts/sync-grammar.sh`(`task sync`)로만 갱신한다.
  `grammar/SOURCE`에 가져온 커밋을 적는다. 한 커밋 안에서 파서와 쿼리가 항상 맞는다.
- 파서는 플러그인이 직접 빌드한다(`tree-sitter generate` → `tree-sitter build`). nvim-treesitter에 의존하지
  않는다. `parser.c`(약 12 MB)는 커밋하지 않는다. 빌드는 2초쯤 걸려서 첫 Cyber 버퍼에서 백그라운드로 돌린다.
- 빌드는 `stdpath('data')/cyber.nvim/build-<pid>`에서 한다. 결과물과 같은 파일시스템이라 rename이 되고, Neovim 둘이
  동시에 빌드해도 서로 지우지 않는다. 실패한 revision은 세션 안에서 자동으로 다시 빌드하지 않는다.
- 결과물은 `stdpath('data')/cyber.nvim/cyber.so`에 두고 `vim.treesitter.language.add`에 경로를 직접 넘긴다.
  nvim-treesitter가 쓰는 `site/parser`를 건드리지 않는다. 문법 소스의 sha256을 `cyber.rev`에 적어 두고
  다르면 다시 빌드한다.
- LSP는 `lsp/cyber.lua`(runtimepath의 `lsp/` 설정)로 제공하고 ftplugin에서 `vim.lsp.enable`을 부른다.
  실행 파일이 없으면 켜지 않는다(버퍼마다 오류가 뜨는 것을 피함).
- Neovim 0.12 이상만 지원한다(2026-11-23 결정). 0.11에서는 경고 한 번을 내고 filetype만 등록한다.
- 옵션은 `vim.g.cyber`. `setup` 호출은 선택이다.
- 들여쓰기는 자체 `indentexpr`(앞 줄 기준, 기본은 -1로 현재 값 유지). `indents.scm`은 nvim-treesitter를
  쓰는 사람을 위해 함께 둔다.

## 알려진 한계

- 쿼리는 runtimepath에서 찾는다. `site/queries/cyber`(nvim-treesitter가 설치한 사본)가 남아 있으면 그쪽이
  먼저 잡힌다. `:checkhealth cyber`가 경고한다.
- `folds.scm`은 없다. 접기는 서버의 foldingRange(`vim.lsp.foldexpr`)를 쓴다.
- Windows는 확인하지 않았다.

## 검증

`task test`: 격리된 headless Neovim 0.12.6에서 filetype, 파서 자동 빌드와 재빌드, 캡처, 들여쓰기,
`cyber-lsp` 연결과 진단, health, 실패한 빌드와 깨진 파서 파일의 복구를 확인한다(51항목).
