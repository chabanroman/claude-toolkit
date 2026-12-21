# Evals: measure a harness change instead of guessing

A **harness change** is any edit to rules (`CLAUDE.md`), skills, agents, hooks or permissions. An eval answers "did it get better or worse?" by running the same real tasks before and after and counting what passes.

`bin/eval-run` is the project-agnostic runner. The tasks live in each project, in `.claude/evals/cases.yaml` (the toolkit only runs them).

## What it does

For every case, `runs` times:

1. `git worktree add --detach` at the case's `base` commit (the parent of the commit that really fixed it), in `../<repo>-eval/`.
2. Runs the suite's `setup` commands there (link `node_modules`, copy `.env`, copy the *current* `.claude/` harness over the old tree).
3. Runs the agent: `claude -p --permission-mode acceptEdits --no-session-persistence --output-format json --allowedTools '<list>'`, prompt on stdin. `-p` denies every tool call that needs approval. The default list only reads (`git status/diff/log/show`, `ls`, `cat`, `grep`), and git's `--output=<file>` (which writes anywhere, abbreviations included) is denied, both by a rule and by `bin/eval-guard`, a hook that checks the command as the shell parses it, so quoting can't slip past (anything its parser doesn't model fails closed: `$`, backticks, braces, globs, a leading `~`, line breaks, here-docs, comments, a variable set before git, unparsable text; `eval-guard --self-test` runs its regression cases); a suite adds the exact commands it needs in `allowed_tools`. The project's own permission rules and hooks apply too. `--agent-cmd` / `EVAL_AGENT_CMD` replaces the whole command, the list included.
4. `git add -A` (outside `node_modules`), counts changed files outside `.claude/`, and runs each check with `BASE` set. A check passes when its exit code is 0.
5. Optional judge: a separate `claude -p` with no tools, settings, hooks, `CLAUDE.md` or MCP servers, started in an empty temporary folder so nothing the agent wrote can configure it. It gets the task, the rubric, the real fix as a reference and the agent's diff, and answers one JSON line `{"pass","score","reason"}`. An answer without that line is asked once more (`judge_attempts` in the JSON); a second miss counts as a fail.
6. Removes the worktree (`--keep` keeps it).

A run passes when every check passes, the file count is within `files_changed_max` and the judge says pass. The table shows pass rates per case, plus the median time (agent + judge wall time), input and output tokens and cost per run; results go to `eval-results/<timestamp>.json` (add it to `.gitignore`).

Time, tokens and cost per run, in the JSON:

| Field | What |
|---|---|
| `agent_seconds`, `judge_seconds` | Wall time of the agent and the judge. `seconds` stays as before: agent plus the harness bookkeeping around it. |
| `agent_usage`, `judge_usage` | From the `result` line of `claude -p --output-format json`: `input_tokens` (uncached input + cache writes + cache reads, summed over every model the session used, subagents included), `output_tokens`, `cache_read_tokens`, `cost_usd` (`total_cost_usd`), `num_turns`, `api_ms`. |

A figure claude didn't report is `null`, never estimated: a custom `--agent-cmd` / `--judge-cmd` that prints plain text gives `null` everywhere, and so does `--judge-cmd none` (no judge fields at all). `cost_usd` is the list price claude computes, also on a subscription where you don't pay per token. Files written before these fields existed still read; their tables show `-`.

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
  env_pass: [NAME]       # optional: more variables to pass through from your shell
  allowed_tools:         # optional: permission rules added to the agent's read-only default; $VARS are expanded
    - Bash(yarn build)
  setup: [shell, shell]  # run in the worktree; $REPO is the main checkout
  prompt_suffix: |       # optional: appended to every case prompt (not shown to the judge); $VARS are expanded.
                         # For what a -p run refuses (approvals, paths outside the worktree), so the agent doesn't
                         # spend turns on denied calls. Environment notes only, never hints about the fix.
  ignore_paths: [docs/improvements.md]  # optional globs: not counted in files_changed, left out of the judge's diff,
                         # listed as files_ignored. For files the harness asks for on every task.
  generated_paths: [.claude/DS_COVERAGE.md]  # optional globs: harness files an allowed command rewrites; reported as
                         # harness_generated instead of harness_changed
  protected_paths: [CLAUDE.md]  # optional: harness files the agent may not edit. Edit/Write on them is denied, and a
                         # run that changes one fails (protected_changed, FAIL line)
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

## Comparing two runs (eval-compare)

```bash
eval-compare                                  # the two newest eval-results/*.json of this repo, older one first
eval-compare eval-results/A.json eval-results/B.json
eval-compare --dir path/to/results            # the two newest files in another folder
```

For each case both files ran: pass rate before and after, `up` / `down` / `same` / `REGRESSION`, and the change in median time, input tokens, output tokens and cost per run (agent + judge). Cases only in the newer file are listed as new, cases only in the older one as gone. It ends with each file's overall pass rate, the rate over the shared cases when the sets differ, and the list of regressions.

- A case **regresses** when its pass rate fell by at least 2 runs' worth: the rate drop times the smaller run count of the two files. 3/3 -> 1/3 regresses; 3/3 -> 2/3 and 2/3 -> 0/1 (one run can't lose two) are `down`, which may be noise.
- Exit code: 1 if anything regressed, 0 if not, 2 for a missing or unreadable file. So `eval-run && eval-compare` can gate a change.
- Runs that ended in an error (setup failed, no worktree) count in neither rate, as in eval-run's table; the `err` column shows them.
- It notes when the two files used a different cases file, agent command or allow-list: then the numbers measure more than the harness change.
- Needs only `python3`; it reuses eval-run's own counting (it must sit next to `eval-run`).

Compare like with like: the same cases, the same `runs`. Comparing a weekly full run to a hook run with `--runs 1` mostly measures noise.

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
- **Not a sandbox.** The agent and the checks run as your user. An allowed `yarn build` runs code the agent may have edited, so only run prompts and repos you trust. Never allow an interpreter or a launcher with a wildcard (`node *`, `python3 *`, `npm run *`, `find *`, `rg *`), nor a wildcard before a git subcommand (`git -C * show`): each one allows any command.
- The agent, checks and judge get a minimal environment (`PATH`, `HOME`, locale, `suite.env`, `suite.env_pass`); only the agent and the judge also get Claude's own sign-in variables. SSH agent and other tokens are not passed.
- The judge is told which files `ignore_paths` left out of the diff and which `generated_paths` an allowed script rewrote, so it grades neither.
- The judge reads the agent's diff and its final message (the hand-over), so a rubric line can grade what the agent reported. Ask for the full hand-over last in `prompt_suffix`: a Stop hook that blocks can otherwise leave only its reply there.
- `bin/eval-guard` also blocks `git grep -O` / `--open-files-in-pager`, which runs a program, so a suite may allow `git -C <repo> grep *`.
- `bin/eval-guard` checks a compound command part by part when every part starts with `git` or a command that only reads or filters (grep, head, cut, sed, ls, cat, echo, cd, …), so `git status | head; grep -rn x src --include=*.js` runs. Command or process substitution, here-docs, line breaks, or any other leading word (export, env, NAME=value) keep the strict whole-line check.
- The JSON lists `harness_changed` (files the agent changed in `.claude/`, `CLAUDE.md` or `.mcp.json`, git-ignored ones included) and `agent_denied` (tool calls refused for lack of permission). Both are also printed as `NOTE`. A changed harness file doesn't fail a run, because some tasks update docs there: read it.
- Keep deploy scripts out of `checks`. Let the project's own deny rules apply (the copied `.claude/settings.json` does this).
