# ccu-lsp

A Language Server Protocol server for [C3](https://c3-lang.org), written in C3.

**Status: planning. Requirements are written; the C3 agent skill comes first, then the server.**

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

## Development

Tools and tasks are managed with [mise](https://mise.jdx.dev): `mise install`, then `mise tasks` to list tasks.

## Documentation

Start with [`docs/requirements/overview.md`](docs/requirements/overview.md). The plan is in [`docs/implementation/roadmap.md`](docs/implementation/roadmap.md), and the reasons behind each decision are in [`docs/adr/`](docs/adr).
