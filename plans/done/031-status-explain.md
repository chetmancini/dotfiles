# 031 — Explain actionable status results

Planned at `b49cf87` on 2026-12-11. P2 · M · low risk · direction. Requires 017.

## Why this matters

Local diagnostics save the user a second run of every failing component. Keep the existing JSON contract for scripts.

bin/status:98–146 captures then discards diagnostics.

`bin/status:98` at the planning commit

```
"$DOCTOR_CMD" --strict >"$TMP_DIR/doctor.out" 2>"$TMP_DIR/doctor.err" || doctor_rc=$?
```

## Scope and drift check

Only edit `bin/status`, `tests/status.bats`, `bin/README.md`. Compare the original code with the working version before making changes.

```sh
git diff --stat b49cf87..HEAD -- bin/status tests/status.bats bin/README.md
```

Stop if changes beyond previously reviewed plans invalidate these assumptions, a fix requires other paths, or a check fails twice after a reasonable repair.

## Implementation and regression tests

1. Add opt-in --explain for failed or warning components with bounded readable relevant details, no eval, no new probes, preserving fast mode, exit codes and default output. Keep --json stdout unchanged by routing explanations to stderr. Run `bash -n bin/status`.
2. Document and test via fake components, including errors, healthy output, JSON and truncation. Run `bats tests/status.bats`.

## Maintenance

Keep diagnostics local.

Use macOS Bash 3.2 compatible shell code and temporary fixtures like `setup_temp_home` in `tests/helpers.bash`. Keep live credentials, real home installs and network services out of tests.

## Verification and handoff

Each check above must exit zero. Finish with `git diff --check` and `make check`. Commit scoped changes on `advisor/dotfiles-improvements` with an imperative subject. Leave the index to the reviewer and keep the branch local.
