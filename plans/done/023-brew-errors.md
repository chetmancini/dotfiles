# 023 — Report incomplete Homebrew results

Planned at `b49cf87` on 2026-12-11. P2 · S · low risk · bug. Requires 017.

## Why this matters

An unavailable package inventory can otherwise look up to date or inflate upgrade counts.

bin/brew-sync:322 and bin/update-everything:164 ignore brew outdated failures.

`bin/brew-sync:322` at the planning commit

```
outdated=$(brew outdated 2>/dev/null || true)
```

## Scope and drift check

Only edit `bin/brew-sync`, `bin/update-everything`, `tests/brew-sync.bats`, `tests/update-everything.bats`. Compare the original code with the working version before making changes.

```sh
git diff --stat b49cf87..HEAD -- bin/brew-sync bin/update-everything tests/brew-sync.bats tests/update-everything.bats
```

Stop if changes beyond previously reviewed plans invalidate these assumptions, a fix requires other paths, or a check fails twice after a reasonable repair.

## Implementation and regression tests

1. Map query failure to brew-sync exit 2 and document it. Preserve 0/1/3. Never infer update counts from failed snapshots, report incomplete checks and fail the task. Run `make shellcheck`.
2. Stub failed queries before and after upgrades, asserting no false success and later task behavior. Run bats tests/brew-sync.bats tests/update-everything.bats. Keep status exit mapping stable.

Use macOS Bash 3.2 compatible shell code and temporary fixtures like `setup_temp_home` in `tests/helpers.bash`. Keep live credentials, real home installs and network services out of tests.

## Verification and handoff

Each check above must exit zero. Finish with `git diff --check` and `make check`. Commit scoped changes on `advisor/dotfiles-improvements` with an imperative subject. Leave the index to the reviewer and keep the branch local.
