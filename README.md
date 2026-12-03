# ccu-lsp

A Language Server Protocol server for [C3](https://c3-lang.org), written in C3. The name reads "C cubed".

**Status: v0.3.** See [Features](#features); known gaps are listed in [`docs/implementation/limitations.md`](docs/implementation/limitations.md).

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
| OS | macOS, Linux, Windows |
| Editor | Any LSP client; tested with Neovim |

## Features

| Feature | Status |
|---|---|
| Syntax errors from the own parser, on every change | Works |
| `c3c` diagnostics on open and save | Works (saved files only; one type error per run) |
| Document symbols | Works |
| Go to definition | Works: locals, module, imports, `path::name`, members through type inference |
| Hover: signature and doc contract | Works |
| Completion: scope, keywords, modules, `path::`, members through type inference | Works |
| Signature help | Works, including named arguments and `@param` text |
| References | Works |
| Workspace symbols | Works: top-level declarations and methods |
| Unknown names and members, on every change | Works (only reported when certain) |
| Rename | Works (inside the workspace) |
| Semantic tokens | Works: names by what they resolve to, keywords and literals (`full` and `range`) |
| Inlay hints | Works: inferred variable types and parameter names |
| Folding ranges | Works |

The project's sources (`sources` in `project.json`, or every `.c3` file under the root), its `.c3l` dependencies and the standard library are indexed at startup.

## Install

Download a binary for macOS (arm64, x86_64), Linux (x86_64) or Windows (x86_64) from the [releases](https://github.com/narusenia/ccu-lsp/releases) and put `ccu-lsp` on your `PATH`, or build from source with [mise](https://mise.jdx.dev):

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
vim.lsp.inlay_hint.enable(true)   -- inlay hints are off by default in Neovim
```

## Configuration

Keys of `initializationOptions` (`init_options` in Neovim). Changes take effect when the server restarts.

| Key | Default | Purpose |
|---|---|---|
| `c3cPath` | `c3c` on `PATH` | The `c3c` executable |
| `stdlibPath` | `<Installed directory>/lib/std` from `c3c --version` | Standard library location |
| `diagnostics.onSave` | `true` | Run `c3c` diagnostics on open and save |
| `logLevel` | `"info"` | `error`, `warn`, `info` or `debug` |

Logs go to stderr (`:LspLog` in Neovim); warnings and errors are also sent to the editor. The `CCU_LSP_LOG` environment variable overrides `logLevel` and also applies before `initialize`.

## Development

Tools and tasks are managed with [mise](https://mise.jdx.dev): `mise install`, then `mise tasks` to list tasks.

| Task | Does |
|---|---|
| `mise run build` | Builds `build/ccu-lsp` |
| `mise run test` | Runs the unit tests (leak-checked), including parsing every standard library file |
| `mise run install` | Builds and copies the binary to `~/.local/bin` |
| `mise run check:nvim` | Checks every feature in headless Neovim on `test/fixtures/sample` and the standard library |
| `mise run skill:check` | Compiles every example of the C3 agent skill |

Agents working on this repository start at [`AGENTS.md`](AGENTS.md).

## Documentation

Start with [`docs/requirements/overview.md`](docs/requirements/overview.md). The plan is in [`docs/implementation/roadmap.md`](docs/implementation/roadmap.md), and the reasons behind each decision are in [`docs/adr/`](docs/adr).

## License

Licensed under either of

- Apache License, Version 2.0 ([`LICENSE-APACHE`](LICENSE-APACHE))
- MIT license ([`LICENSE-MIT`](LICENSE-MIT))

at your option. Unless you explicitly state otherwise, any contribution intentionally submitted for inclusion in this work, as defined in the Apache-2.0 license, shall be dual licensed as above, without any additional terms or conditions.
