# 024 — Keep deep status machine readable

Planned at `b49cf87` on 2026-12-11. P2 · S · low risk · bug. Requires 017.

## Why this matters

Consumers need a structured result even when the selected installation profile is invalid.

bin/status:131 calls load_install_profile under errexit.

`bin/status:131` at the planning commit

```
load_install_profile
```

## Scope and drift check

Only edit `bin/status`, `tests/status.bats`. Compare the original code with the working version before making changes.

```sh
git diff --stat b49cf87..HEAD -- bin/status tests/status.bats
```

Stop if changes beyond previously reviewed plans invalidate these assumptions, a fix requires other paths, or a check fails twice after a reasonable repair.

## Implementation and regression tests

1. Capture failure, skip brew invocation, populate a meaningful component error and return 2 through the normal serializer. Run `bash -n bin/status`.
2. Test invalid and empty saved profiles with fake commands, v1 JSON, component order and human output. Run `bats tests/status.bats`.

## Maintenance

Keep stderr separate from JSON.

Use macOS Bash 3.2 compatible shell code and temporary fixtures like `setup_temp_home` in `tests/helpers.bash`. Keep live credentials, real home installs and network services out of tests.

## Verification and handoff

Each check above must exit zero. Finish with `git diff --check` and `make check`. Commit scoped changes on `advisor/dotfiles-improvements` with an imperative subject. Leave the index to the reviewer and keep the branch local.
