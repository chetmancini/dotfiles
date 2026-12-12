# 029 — Align mise policy documentation

Planned at `b49cf87` on 2026-12-11. P3 · S · low risk · docs. Requires 017.

## Why this matters

Setup guidance should agree with the versions and platform choices the installer actually uses.

docs/package-managers.md:16–23 conflicts with install.sh:353 and mise/config.toml:6–7,23–24.

`mise/config.toml:6` at the planning commit

```
self_update.auto = "3d"
```

## Scope and drift check

Only edit `docs/package-managers.md`, `README.md`, `CLAUDE.md`. Compare the original code with the working version before making changes.

```sh
git diff --stat b49cf87..HEAD -- docs/package-managers.md README.md CLAUDE.md
```

Stop if changes beyond previously reviewed plans invalidate these assumptions, a fix requires other paths, or a check fails twice after a reasonable repair.

## Implementation and regression tests

1. Document minimal gh/delta including Intel Mac, full profiles, exact pins, self 3d/1d versus daily 24h/3d settings and CLI ownership consistently. Run `git diff --check`.
2. Check against manifests and run bats tests/install-profiles.bats. Keep policy wording tied to declared settings.

Use macOS Bash 3.2 compatible shell code and temporary fixtures like `setup_temp_home` in `tests/helpers.bash`. Keep live credentials, real home installs and network services out of tests.

## Verification and handoff

Each check above must exit zero. Finish with `git diff --check` and `make check`. Commit scoped changes on `advisor/dotfiles-improvements` with an imperative subject. Leave the index to the reviewer and keep the branch local.
