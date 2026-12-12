# 020 — Preserve staged work during updates

Planned at `b49cf87` on 2026-12-11. P1 · M · medium risk · bug. Requires 017.

## Why this matters

The updater must preserve the boundary between staged and unstaged changes, even within one file.

bin/update-everything:475 and :485 pop without --index and suppress failure.

`bin/update-everything:475` at the planning commit

```
if git stash pop 2>/dev/null; then
```

## Scope and drift check

Only edit `bin/update-everything`, `tests/update-everything.bats`. Compare the original code with the working version before making changes.

```sh
git diff --stat b49cf87..HEAD -- bin/update-everything tests/update-everything.bats
```

Stop if changes beyond previously reviewed plans invalidate these assumptions, a fix requires other paths, or a check fails twice after a reasonable repair.

## Implementation and regression tests

1. Restore only this run’s stash with index on both pull outcomes. Report conflicts, retain recoverable stash and protect older entries. Run `bash -n bin/update-everything`.
2. Extend setup_git_repo tests with split staged/unstaged edits, pull failure and conflict, checking index, worktree and stash. Run `bats tests/update-everything.bats`.

## Maintenance

Never reset user work.

Use macOS Bash 3.2 compatible shell code and temporary fixtures like `setup_temp_home` in `tests/helpers.bash`. Keep live credentials, real home installs and network services out of tests.

## Verification and handoff

Each check above must exit zero. Finish with `git diff --check` and `make check`. Commit scoped changes on `advisor/dotfiles-improvements` with an imperative subject. Leave the index to the reviewer and keep the branch local.
