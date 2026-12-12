# 026 — Report linked worktrees

Planned at `b49cf87` on 2026-12-11. P2 · S · low risk · bug. Requires 017.

## Why this matters

Git linked worktrees use a file for .git. Skipping these paths hides dirty checkouts.

bin/repo-report:189 and :195 require a .git directory.

`bin/repo-report:189` at the planning commit

```
[[ -d "$repo/.git" ]] || continue
```

## Scope and drift check

Only edit `bin/repo-report`, `tests/repo-report.bats`. Compare the original code with the working version before making changes.

```sh
git diff --stat b49cf87..HEAD -- bin/repo-report tests/repo-report.bats
```

Stop if changes beyond previously reviewed plans invalidate these assumptions, a fix requires other paths, or a check fails twice after a reasonable repair.

## Implementation and regression tests

1. Recognize valid gitfiles in root and one-level child scans, preserving depth and exit codes. Run `bash -n bin/repo-report`.
2. Test clean and dirty linked worktrees as direct and child paths in temporary repositories. Run `bats tests/repo-report.bats`.

## Maintenance

Leave automated pulling unchanged.

Use macOS Bash 3.2 compatible shell code and temporary fixtures like `setup_temp_home` in `tests/helpers.bash`. Keep live credentials, real home installs and network services out of tests.

## Verification and handoff

Each check above must exit zero. Finish with `git diff --check` and `make check`. Commit scoped changes on `advisor/dotfiles-improvements` with an imperative subject. Leave the index to the reviewer and keep the branch local.
