# csq-lsp — agent guide

csq-lsp is a Language Server Protocol server for C3, written in C3 (c3c 0.8.x).

## Where things are

- Requirements: `docs/requirements/` (`REQ-{SCOPE}-{SEQ}`; start at `overview.md`)
- Plan: `docs/implementation/roadmap.md`
- Decisions: `docs/adr/`
- Session handoffs: `docs/handoff/` (never at the repository root)
- C3 agent skill and rules: `.agents/skills/c3/`, `.agents/rules/c3.md` (`.claude/` symlinks into `.agents/`)

## Rules

- **Tools and tasks** are managed with mise (`mise.toml`). Run `mise install` once, then `mise run <task>`; add new tools and repeatable commands there, not in ad hoc scripts. `c3c` is pinned there (`github:c3lang/c3c`).

- **C3 code**: read the `c3` skill before writing C3. Do not guess syntax or APIs from C or other languages; check the skill references or `lib/std` of the installed c3c. Verify with `c3c` after writing.
- **Edit `.agents/`**, not `.claude/`: `.claude/` only holds symlinks.
- **Language**: everything in English (docs, code, comments, commit messages).
- **Docs consistency**: when finishing a piece of work, check whether it affects the requirements, ADRs or roadmap under `docs/`, and if it does, ask the user whether to update them.
