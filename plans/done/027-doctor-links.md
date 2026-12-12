# 027 — Reduce doctor startup costs

Planned at `b49cf87` on 2026-12-11. P2 · S · low risk · perf. Requires 017.

## Why this matters

Spawning two interpreters per link slows down every fast status invocation.

bin/doctor:65 launches Python twice per link.

`bin/doctor:65` at the planning commit

```
resolved_target="$(resolve_path "$target")"
```

## Scope and drift check

Only edit `bin/doctor`, `tests/doctor.bats`. Compare the original code with the working version before making changes.

```sh
git diff --stat b49cf87..HEAD -- bin/doctor tests/doctor.bats
```

Stop if changes beyond previously reviewed plans invalidate these assumptions, a fix requires other paths, or a check fails twice after a reasonable repair.

## Implementation and regression tests

1. Use Bash file identity for healthy symlinks with explicit existence checks, retaining accurate diagnostics and relative/dangling behavior. Run `bash -n bin/doctor`.
2. Test relative, dangling, wrong and missing links plus bounded Python invocations with a counting shim. Run `bats tests/doctor.bats`.

## Maintenance

Preserve unrelated pnpm path resolution.

Use macOS Bash 3.2 compatible shell code and temporary fixtures like `setup_temp_home` in `tests/helpers.bash`. Keep live credentials, real home installs and network services out of tests.

## Verification and handoff

Each check above must exit zero. Finish with `git diff --check` and `make check`. Commit scoped changes on `advisor/dotfiles-improvements` with an imperative subject. Leave the index to the reviewer and keep the branch local.
