# Промпт: створити базові eval для будь-якого проєкту

Універсальний промпт для Claude Code. Він працює в будь-якому репозиторії з git-історією: знаходить реально виправлені задачі, складає з них `.claude/evals/cases.yaml` під раннер `bin/eval-run` з claude-toolkit і перевіряє, що кейси взагалі запускаються. Нічого не комітить.

**Де запускати:** у корені проєкту (не в тулкіті), у новій гілці, з чистим деревом.
**Передумови:** `eval-run` у `PATH`, `pip3 install pyyaml`. Опис формату: [EVALS.md](EVALS.md).
**Скільки це коштує:** сам промпт лише читає історію й запускає `--dry-run` (без агента). Реальні прогони потім запускаєш ти.

```text
Work only in this repository. Do not commit, push, deploy, or touch any other repository. Create a new branch `harness-evals` first if the tree is clean; if it is not clean, stop and tell me.

Goal: create a small base eval suite for this project, for the runner `eval-run` from claude-toolkit (read its docs first: docs/EVALS.md in the claude-toolkit repo, or run `eval-run -h`; the file format is .claude/evals/cases.yaml).

1. Understand the project (read only): README, CLAUDE.md, package.json / Makefile / pyproject, .claude/ (commands, agents, hooks, skills, settings.json). Find out which verification commands REALLY exist (build, typecheck, lint, test). Never invent a command. If the project has none, the checks are limited to "no unwanted files changed" and a rubric for the judge; tell me that clearly.

2. Find candidate tasks in `git log` (last 3-6 months): small to medium bug fixes and features that a person could describe by symptom, touching 1-8 files, whose parent commit still builds. Skip merges, dependency bumps, formatting-only, release and docs commits. Pick 5 to 8, mixed: some one-file fixes, one or two multi-file ones, one that needs reading a spec or contract if the project has such docs.

3. For each, check that `base` (the parent of the fixing commit) exists and, when a build command exists, builds. Use `eval-run --dry-run --only <id>` (it makes a worktree at base, runs setup and checks, and starts no agent). Drop or fix cases that fail on the base for reasons unrelated to the task.

4. Write `.claude/evals/cases.yaml`:
   - `suite`: timeout_s, check_timeout_s, `setup` (link node_modules / copy .env from $REPO, and copy the CURRENT .claude/commands|agents|hooks|skills|settings.json over the old tree so each run tests today's harness on old code), and `tag_paths` mapping harness files to tags (use "*" for files that affect every case; unmapped harness files select all cases).
   - each case: `id` (short slug), `title`, `tags` (feature area + `smoke` for the 2 cheapest cases + `hard` where it applies), `base`, `fix_commit` (only the judge sees it), `runs: 3`, `files_changed_max` (real file count + about 1), `prompt` written like a ticket (symptom, constraints, how to reproduce; NEVER the solution or file names the ticket author would not know), `checks` (only existing commands, plus a "no dependency changes" check if the project has a lockfile), and `rubric` (3-5 testable lines about HOW the fix should look, based on the real fix).
   - If the project uses a slash command for tasks (for example /ticket or /task), start each prompt with it, the same way a person would.

5. Write `.claude/evals/README.md` (short, in the project's documentation language): the case table (id, real fix, what it tests), how to run (`--dry-run`, `--runs 1 --judge-cmd none`, full run), and how to add a case.

6. Add `eval-results/` to .gitignore.

7. Validate: `eval-run --dry-run` for every case. Report which pass. Do not run the agent (no real runs) without my explicit OK; they use real tokens and time.

At the end give me: the list of cases with the real fix commit for each, the checks used and why, anything you could not verify, and the exact commands to start with: `eval-run --only <cheapest-id> --runs 1 --judge-cmd none` first, then the full run. Leave everything uncommitted for my review.
```
