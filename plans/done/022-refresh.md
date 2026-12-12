# 022 — Preserve a usable secrets cache

Planned at `b49cf87` on 2026-12-11. P1 · S · medium risk · bug. Requires 017.

## Why this matters

When the vault cannot be read, the last good cache must retain its age and contents. Existing local copies are user-owned.

api_keys_1password.sh.template:109 rewrites the cache with zero successful reads.

`api_keys_1password.sh.template:120` at the planning commit

```
echo "dotfiles: secrets refreshed (${ok}/${total} fetched, cached in ${cache})." >&2
```

## Scope and drift check

Only edit `api_keys_1password.sh.template`, `tests/zsh-startup.bats`. Compare the original code with the working version before making changes.

```sh
git diff --stat b49cf87..HEAD -- api_keys_1password.sh.template tests/zsh-startup.bats
```

Stop if changes beyond previously reviewed plans invalidate these assumptions, a fix requires other paths, or a check fails twice after a reasonable repair.

## Implementation and regression tests

1. Fail safely on total fetch or write failure, preserve old cache and mtime, retain prior values on partial refresh, clean temps and keep mode 0600. Run `zsh -fn api_keys_1password.sh.template`.
2. Test fake op success, partial, zero, write failure and escaped values with temp HOME. Run `bats tests/zsh-startup.bats`.

## Maintenance

Startup must stay prompt-free.

Use macOS Bash 3.2 compatible shell code and temporary fixtures like `setup_temp_home` in `tests/helpers.bash`. Keep live credentials, real home installs and network services out of tests.

## Verification and handoff

Each check above must exit zero. Finish with `git diff --check` and `make check`. Commit scoped changes on `advisor/dotfiles-improvements` with an imperative subject. Leave the index to the reviewer and keep the branch local.
