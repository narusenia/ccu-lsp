# ADR-0005: C3 agent skill and rules under `.agents/`

- Status: Accepted
- Date: 2026-12-02

## Context

C3 is new and changes between versions; agents tend to write C or other languages' syntax. The skill is also a deliverable for reuse in other projects and other agents.

## Decision

- One skill at `.agents/skills/c3/` and one rule file at `.agents/rules/c3.md`
- `.claude/skills/c3` and `.claude/rules` are symlinks into `.agents/`
- Target c3c 0.8.x; every example is compiled with `c3c`; the compiler wins over documentation
- Evaluate with and without the skill (REQ-AI-003)

## Consequences

- The skill must be re-verified (`check.sh`) when the target c3c version changes
