# C3 skill evals

Tasks that agents commonly get wrong in C3. Each task is solved by a fresh subagent twice: once with the `c3` skill and rules available, once without. Solutions are graded by building and running them with the pinned c3c.

## Layout

- `tasks/<name>/task.md` — the prompt given to the agent, verbatim
- `tasks/<name>/grade.sh <solution-dir>` — exits 0 when the solution passes
- `grade.sh <results-dir>` — grades every `<results-dir>/<name>/` and prints a table

## Running

1. For each task, give a subagent the text of `task.md` and a writable empty directory `<results-dir>/<name>/`. Do not give it the expected output beyond what `task.md` says.
   - With skill: tell it to read `.agents/skills/c3/SKILL.md` and `.agents/rules/c3.md` first.
   - Without skill: tell it not to read `.agents/` and not to use `lib/std` lookups beyond what it would normally do.
   - In both cases the agent may run `c3c` to check its work.
2. `bash .agents/skills/c3/evals/grade.sh <results-dir>`

Keep results outside the repository (for example under `build/evals/`).
