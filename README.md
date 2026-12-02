# ccu-lsp

A Language Server Protocol server for [C3](https://c3-lang.org), written in C3. The name reads "C cubed".

**Status: v0.1 in progress.** Syntax diagnostics, document symbols, go to definition, hover and completion work; `c3c` diagnostics and release binaries are next. Known gaps are listed in [`docs/implementation/limitations.md`](docs/implementation/limitations.md).

[![AI Slop](https://narusenia.github.io/ai-slop-badge/badges/ai-slop-mini-clean.svg)](https://narusenia.github.io/ai-slop-badge/)

## Goals

- **Rich** — accurate member completion, references, rename, semantic tokens and inlay hints
- **Lightweight** — one native binary; needs only `c3c` on `PATH` for compiler diagnostics
- **Written in C3** — dogfooding the language and its standard library
- **AI ready** — ships a C3 agent skill and rules in [`.agents/`](.agents)

## Support

| Item | Support |
|---|---|
| C3 | c3c 0.8.x |
| OS | macOS, Linux; Windows best effort |
| Editor | Any LSP client; tested with Neovim |

## Install

Release binaries are not published yet. Build from source with [mise](https://mise.jdx.dev):

```sh
mise install          # pinned c3c
mise run install      # builds and copies ccu-lsp to ~/.local/bin (override with CCU_LSP_INSTALL_DIR)
```

## Neovim

Neovim 0.11 or later, with the built-in LSP client:

```lua
vim.lsp.config("ccu_lsp", {
  cmd = { vim.fn.expand("~/.local/bin/ccu-lsp") },
  filetypes = { "c3" },
  root_markers = { "project.json", ".git" },
  -- Optional; all keys have defaults:
  -- init_options = { c3cPath = "c3c", stdlibPath = "/path/to/lib/std", logLevel = "info" },
})
vim.lsp.enable("ccu_lsp")
```

The standard library is found through `c3c --version` when `c3c` is on `PATH`; set `stdlibPath` otherwise. Logs go to stderr (`:LspLog`); `CCU_LSP_LOG=debug` raises the level.

## Development

Tools and tasks are managed with [mise](https://mise.jdx.dev): `mise install`, then `mise tasks` to list tasks.

## Documentation

Start with [`docs/requirements/overview.md`](docs/requirements/overview.md). The plan is in [`docs/implementation/roadmap.md`](docs/implementation/roadmap.md), and the reasons behind each decision are in [`docs/adr/`](docs/adr).
