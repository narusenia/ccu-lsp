# Roadmap

| Stage | Content | Done when |
|---|---|---|
| S0 | C3 agent skill, rules and evals (REQ-AI) | First-try pass rate is higher with the skill than without |
| v0.1 | Parser, index, diagnostics, REQ-FEAT-001, REQ-OPS | Works in Neovim on a sample project and the standard library (released as v0.1.0) |
| v0.2 | Type inference, `.c3l` libraries, REQ-FEAT-002 | Member completion works for every REQ-CORE-006 case (released as v0.2.0) |
| v0.3 | REQ-FEAT-003 | Rename, semantic tokens, inlay hints and folding work in Neovim (released as v0.3.0) |

## Notes

- Gaps accepted for v0.1 are listed in [limitations.md](limitations.md).
- v0.1 indexes the standard library and the workspace synchronously before answering `initialize` (about 0.2-0.3 s for the standard library). The reader and diagnostics threads of ADR-0003 (REQ-CORE-004) are in place; moving indexing off the startup path is left for later.
