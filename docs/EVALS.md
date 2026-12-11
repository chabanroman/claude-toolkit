# Evals: measure a harness change instead of guessing

A **harness change** is any edit to rules (`CLAUDE.md`), skills, agents, hooks or permissions. An eval answers "did it get better or worse?" by running the same real tasks before and after and counting what passes.

`bin/eval-run` is the project-agnostic runner. The tasks live in each project, in `.claude/evals/cases.yaml` (the toolkit only runs them).

## What it does

For every case, `runs` times:

1. `git worktree add --detach` at the case's `base` commit (the parent of the commit that really fixed it), in `../<repo>-eval/`.
2. Runs the suite's `setup` commands there (link `node_modules`, copy `.env`, copy the *current* `.claude/` harness over the old tree).
3. Runs the agent: `claude -p --permission-mode acceptEdits --no-session-persistence --allowedTools '<yarn, git read, ...>'`, prompt on stdin. Nothing is committed or pushed. `-p` denies every tool call that needs approval, so the Bash commands the agent needs for verification are allow-listed (override with `--agent-cmd` / `EVAL_AGENT_CMD`); the project's own deny rules and hooks still apply.
4. `git add -A` (outside `node_modules`), counts changed files outside `.claude/`, and runs each check with `BASE` set. A check passes when its exit code is 0.
5. Optional judge: `claude -p --permission-mode dontAsk` gets the task, the rubric, the real fix as a reference and the agent's diff, and answers one JSON line `{"pass","score","reason"}`.
6. Removes the worktree (`--keep` keeps it).

A run passes when every check passes, the file count is within `files_changed_max` and the judge says pass. The table shows pass rates per case, results go to `eval-results/<timestamp>.json` (add it to `.gitignore`).

```bash
eval-run --dry-run                       # worktrees + setup + checks, no agent, no judge: validates the cases
eval-run --only price-poll-stall --runs 1 --judge-cmd none
eval-run                                 # everything, with each case's own `runs`
eval-run --tags polling,ds               # only cases that carry one of these tags
eval-run --changed-since HEAD~1 --runs 1 # only cases related to the files changed in the last commit
```

Needs `python3`, `git`, and PyYAML (`pip3 install pyyaml`) or `ruby` to read YAML. The agent and judge commands are plain shell, so `--agent-cmd` can be a fake for testing the runner without Claude: it gets `EVAL_CASE`, `EVAL_RUN`, `EVAL_BASE` in its environment.

## cases.yaml

```yaml
suite:
  timeout_s: 1800        # per agent run
  check_timeout_s: 900   # per check
  env: {KEY: value}      # exported to the agent and the checks; $VARS are expanded
  setup: [shell, shell]  # run in the worktree; $REPO is the main checkout
  tag_paths:             # optional: changed file (glob) -> tags to run, see "Selective runs"
    ".claude/commands/ticket.md": ["*"]
    ".claude/hooks/ds-*.sh": [ds]
cases:
  - id: short-name
    base: <commit>       # code before the real fix
    fix_commit: <commit> # optional, only shown to the judge
    tags: [polling, smoke]  # optional: what the case exercises, used by --tags and tag_paths
    runs: 3              # LLM runs vary: 3 is the minimum for a rate
    files_changed_max: 3
    prompt: |            # what you would type, e.g. "/ticket ..."
    checks: [{name: build, cmd: "yarn build"}]   # only commands that exist in the project
    rubric: |            # one testable line each
```

Good cases: shipped, small to medium, with a symptom a person could describe, whose base builds. Write the prompt like the ticket (symptom and constraints), never the solution.

## Selective runs (tags)

A full run is `cases x runs` agent sessions, so running everything after every small edit is wasteful. Tags let a change run only the cases it can affect. Everything is optional; a cases.yaml without tags behaves as before.

- `tags: [a, b]` on a case says what it exercises (a feature area, a skill, `smoke` for a cheap pair, `hard`).
- `--tags a,b` runs the cases that carry **any** of those tags.
- `suite.tag_paths` maps path globs (relative to the repo root; `**` crosses folders, `*` stays in one) to tags.
- `--changed-since REV` lists the files changed between `REV` and `HEAD`, looks each up in `tag_paths` (tags of all matching globs are joined) and runs the cases that carry one of the resulting tags.
  - A tag `"*"` in a mapping selects every case. An empty list (`[]`) means "known file, selects nothing" (for example the eval files themselves).
  - A changed **harness** file (`suite.harness_paths`, default `CLAUDE.md` and `.claude/**`) that matches no glob selects **every** case: the safe default for a file nobody mapped.
  - Changes outside the harness and outside `tag_paths` (plain source code) select nothing, and `eval-run` exits with "no cases selected" without writing results.
- `--only`, `--tags` and `--changed-since` combine with AND. The results JSON records the `selected` ids.

## Running automatically

The runner only measures; when to run is the project's choice. For CDP (see its `.claude/evals/README.md`): a local git `post-commit` hook runs `eval-run --changed-since HEAD~1 --runs 1` in the background after a commit that touched the harness, and a weekly `launchd` job on the Mac runs the full suite with `--runs 3`. Both go through one lock script so two runs never overlap.

## Setting up evals in a project that has none

Use [BASE_EVALS_PROMPT.md](BASE_EVALS_PROMPT.md): a prompt for Claude Code that finds shipped fixes in the git history, writes `.claude/evals/cases.yaml` with checks the project really has, and validates it with `eval-run --dry-run`.

## Reading the numbers

- Compare **before / after the same harness change on the same cases**, same `runs`. One run is an anecdote; three gives you a rate; differences of one run out of 21 are noise.
- A check failing in every run is usually a broken case (does the base build? is `setup` complete?). Run `--dry-run` first.
- The judge is a second model: spot-check a few of its verdicts in the JSON before trusting the column.
- Cost: every run is a full agent session plus a judge call. Start with `--only` and `--runs 1`.

## Caveats

- Worktrees live next to the repo as `<repo>-eval/`. `wt-clean` may sweep kept ones once they look merged; that is fine.
- Check commands and the agent run on your machine with your credentials. Keep deploy scripts out of `checks`, and let the project's own deny rules apply (the copied `.claude/settings.json` does this).
