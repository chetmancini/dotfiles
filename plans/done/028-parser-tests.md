# 028 — Test production Brewfile parsing

Planned at `b49cf87` on 2026-12-11. P2 · S · low risk · tests. Requires 017.

## Why this matters

The old dry-run test never requested a dry run. Duplicating parsing logic also allows a broken production parser to pass.

tests/brew-sync.bats:65 and :87 copy parsers.

`tests/brew-sync.bats:131` at the planning commit

```
run env BREWFILE="$TMP_BREWFILE" PATH="$fake_bin:$PATH" "$DOTFILES_DIR/bin/brew-sync" --check
```

## Scope and drift check

Only edit `tests/brew-sync.bats`. Compare the original code with the working version before making changes.

```sh
git diff --stat b49cf87..HEAD -- tests/brew-sync.bats
```

Stop if changes beyond previously reviewed plans invalidate these assumptions, a fix requires other paths, or a check fails twice after a reasonable repair.

## Implementation and regression tests

1. Use BREW_SYNC_SOURCE_ONLY=1 like the existing prune test with isolated HOME. Verify quotes, comments, prefixes, indentation and kind separation using real helpers. Run `bats tests/brew-sync.bats`.
2. Correct the dry-run test at :131 to exercise a mutating mode with --dry-run and compare bytes. Run `bats tests/brew-sync.bats`.

## Maintenance

Avoid grep extraction.

Use macOS Bash 3.2 compatible shell code and temporary fixtures like `setup_temp_home` in `tests/helpers.bash`. Keep live credentials, real home installs and network services out of tests.

## Verification and handoff

Each check above must exit zero. Finish with `git diff --check` and `make check`. Commit scoped changes on `advisor/dotfiles-improvements` with an imperative subject. Leave the index to the reviewer and keep the branch local.
