# AI requirements (agent skill and rules)

The biggest risk when agents write C3 is falling back on habits from C and other languages. The skill and rules exist to prevent that (ADR-0005).

## REQ-AI-001: C3 agent skill

| Item | Value |
|------|-------|
| ID | REQ-AI-001 |
| Priority | Must |
| Status | Draft |

### Description

A single skill at `.agents/skills/c3/`, targeting c3c 0.8.x. It focuses on writing correct C3, not on mirroring the documentation.

- `SKILL.md` (about 200 lines): differences from C and other languages, mistakes agents commonly make, minimal idiomatic code, and pointers to the references
- `references/*.md`: exact rules and verified examples per topic, including `c3c-cli.md` (project.json, `init` / `build` / `compile` / `run` / `test`, `-C`, `--lsp`, `.c3l` libraries)
- Standard library: only commonly used modules (io, String / DString, List / HashMap, mem / allocators, os::process, json, threads)
- `examples/` with `check.sh` to re-verify every example

Sources, in order of authority: `c3c` 0.8.6 behavior, `c3lang/c3c` at tag `v0.8.6` (grammar, tests, `lib/std`), `c3lang/c3-web` (documentation source), `c3lang/c3-spec`. The skill summarizes; it does not copy source text.

### Acceptance criteria

- [ ] Every code example compiles with `c3c` 0.8.6 (`check.sh` passes)
- [ ] Each common mistake lists the `c3c` error it produces
- [ ] Where documentation and compiler disagree, the compiler's behavior is documented and the difference is noted

### Dependencies

- None

## REQ-AI-002: C3 agent rules

| Item | Value |
|------|-------|
| ID | REQ-AI-002 |
| Priority | Must |
| Status | Draft |

### Description

`.agents/rules/c3.md` (about 50 lines): only must and must-not rules, loaded when C3 files are touched (`paths: ["**/*.c3", "**/*.c3i", "project.json"]`). Details live in the skill. Tool-specific syntax is limited to the frontmatter.

### Acceptance criteria

- [ ] Loaded automatically when a `.c3` file is edited in Claude Code

### Dependencies

- REQ-AI-001

## REQ-AI-003: Skill evals

| Item | Value |
|------|-------|
| ID | REQ-AI-003 |
| Priority | Must |
| Status | Draft |

### Description

Tasks in `.agents/skills/c3/evals/`: the seven basic ones (line count, a generic function over `List`, optionals and faults, an interface, the temp allocator, a `HashMap`, a two-module project) plus three harder ones on areas where agents have no fallback habits: macros with `#expr` parameters and trailing bodies, compile-time reflection with `$foreach`, and contracts with a `bitstruct`. Subagents solve them with and without the skill.

The main metric is the first-try pass rate. Agents may iterate with `c3c`, so the final result alone does not separate the two conditions (round 1: 7/7 in both). Before compiling anything, an agent saves its first draft (`main.first.c3`, or `first/` for the project task); the grader builds the first draft and the final solution. Failures feed back into the skill and rules for one or two rounds.

Round 2 (10 tasks, one subagent per task and condition): first try 8/10 with the skill, 5/10 without; final 10/10 in both. The two first-draft failures with the skill (`Type.kindof`, implicit widening of an arithmetic result) and a `HashMap.keys` leak seen in both conditions were fed back into the skill and rules.

### Acceptance criteria

- [x] The first-try pass rate with the skill is higher than without it
- [x] Every final solution passes in both conditions
- [x] Tasks and the grading script are committed

### Dependencies

- REQ-AI-001, REQ-AI-002
