---
name: release
description: 'Cut a claude-toolkit release: move the Unreleased changelog bullets under a new version, bump VERSION, commit and tag locally, then print the push and GitHub release commands; runs them only on yes.'
argument-hint: '[patch|minor|major]'
disable-model-invocation: true
allowed-tools: Read, Edit, Bash(git status:*), Bash(git branch:*), Bash(git rev-parse:*), Bash(git log:*), Bash(git diff:*), Bash(git tag -l:*), Bash(git add CHANGELOG.md VERSION), Bash(git commit:*), Bash(git tag -a:*), Bash(date:*)
---

Release bump: $ARGUMENTS (empty = minor)

Versioning: **patch** = fixes and wording · **minor** = new skills, agents, hooks or `bin/` helpers · **major** = breaking install or workflow changes (a renamed slash command, a new required step on every machine).

1. **Refuse unless all of these hold**, and say which one failed:
   - this is the claude-toolkit repo (`git rev-parse --show-toplevel` ends in `claude-toolkit`): it is the one repo where commits to `main` are allowed;
   - the branch is `main` and `git status --porcelain` is empty;
   - `## Unreleased` in `CHANGELOG.md` has at least one bullet;
   - `$ARGUMENTS` is empty, `patch`, `minor` or `major`.
2. **Compute.** Read `VERSION` (`X.Y.Z`). patch → `X.Y.(Z+1)`; minor → `X.(Y+1).0`; major → `(X+1).0.0`. If tag `v<new>` already exists (`git tag -l`), stop. Show the old version, the new one, today's date (`date +%F`) and the Unreleased bullets as they are, then ask: "Release v<new>?" Change nothing before the yes.
3. **Write.** In `CHANGELOG.md`: move every Unreleased bullet, in order, under a new heading `## <new> — <YYYY-MM-DD>`, placed directly above the newest existing version heading (any `## Planned` section stays where it is). Leave `## Unreleased` on top, empty. Write `<new>` to `VERSION` (one line, trailing newline). Show `git diff`.
4. **Commit and tag locally.** `git add CHANGELOG.md VERSION`, `git commit -m "release: v<new>"`, `git tag -a v<new> -m "v<new>"`. No other files, no AI mention.
5. **Print, don't run**, the next commands:
   ```bash
   git push origin main
   git push origin v<new>
   gh release create v<new> --title "v<new>" --notes "<that version's bullets from CHANGELOG.md>"
   ```
   Ask once: "Push and create the GitHub release?" Run them only on an explicit yes in this session. (`toolkit-sync` would also push the commit, but not the tag.)
