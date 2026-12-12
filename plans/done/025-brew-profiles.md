# 025 — Keep optional packages out of core

Planned at `b49cf87` on 2026-12-11. P2 · M · medium risk · bug. Requires 017.

## Why this matters

Regeneration should respect the same opt-in package boundaries as drift checks and additions.

bin/brew-sync:649 dumps all packages and prunes only policy and dependencies.

`bin/brew-sync:649` at the planning commit

```
brew bundle dump --file="$BREWFILE" --force
```

## Scope and drift check

Only edit `bin/brew-sync`, `tests/brew-sync.bats`. Compare the original code with the working version before making changes.

```sh
git diff --stat b49cf87..HEAD -- bin/brew-sync tests/brew-sync.bats
```

Stop if changes beyond previously reviewed plans invalidate these assumptions, a fix requires other paths, or a check fails twice after a reasonable repair.

## Implementation and regression tests

1. Filter optional and OpenClaw formulae and casks with existing normalization, preserving explicit core overlaps, shared taps, backup and dry-run. Run `bash -n bin/brew-sync`.
2. Test actual --update with fake brew dump and temporary files including tap-qualified names, missing optional file and untouched optional inputs. Run `bats tests/brew-sync.bats`.

## Maintenance

Keep --add aligned.

Use macOS Bash 3.2 compatible shell code and temporary fixtures like `setup_temp_home` in `tests/helpers.bash`. Keep live credentials, real home installs and network services out of tests.

## Verification and handoff

Each check above must exit zero. Finish with `git diff --check` and `make check`. Commit scoped changes on `advisor/dotfiles-improvements` with an imperative subject. Leave the index to the reviewer and keep the branch local.
