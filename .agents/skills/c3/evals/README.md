# C3 skill evals

Tasks that agents commonly get wrong in C3. Each task is solved by a fresh subagent twice: once with the `c3` skill and rules available, once without. Solutions are graded by building and running them with the pinned c3c. The main metric is the first-try pass rate (REQ-AI-003): the agent saves its first draft before compiling anything, and the grader checks both the draft and the final solution.

## Layout

- `tasks/<name>/task.md` — the prompt given to the agent, verbatim
- `tasks/<name>/grade.sh <solution-dir>` — exits 0 when the solution passes
- `grade.sh <results-dir>` — grades the final solution and the first draft of every `<results-dir>/<name>/` and prints the first-try and final scores

## Running

1. For each task, give a subagent the text of `task.md` and a writable empty directory `<results-dir>/<name>/`. Do not give it the expected output beyond what `task.md` says.
   - With skill: tell it to read `.agents/skills/c3/SKILL.md` and `.agents/rules/c3.md` first.
   - Without skill: tell it not to read `.agents/` and not to use `lib/std` lookups beyond what it would normally do.
   - In both cases the agent may run `c3c` to check its work, but before running it the first time it saves its first draft: a copy of `main.c3` as `main.first.c3`, or, for a project task, a copy of the project as `first/` in the output directory. It never edits the draft afterwards.
2. `mise run skill:grade <results-dir>`

Keep results outside the repository (for example in a scratchpad directory): the `c3` rule is loaded by path, so solutions under the repository would pull it into the run without the skill. Reference answers live in `build/evals/ref/` (git-ignored) and pass every task.
