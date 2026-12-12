# 017 — Restore local verification

Planned at b49cf87 on 2026-12-11. P1, M, low risk, tooling. Depends on none.

## Scope and drift check

Only edit `Makefile scripts/lint-toml.py scripts/pre-commit scripts/test-install-smoke.sh bin/brew-sync bin/cheatsheet bin/dashboard bin/update-everything tests/brew-sync.bats README.md`. Run `git diff --stat b49cf87..HEAD -- Makefile scripts/lint-toml.py scripts/pre-commit scripts/test-install-smoke.sh bin/brew-sync bin/cheatsheet bin/dashboard bin/update-everything tests/brew-sync.bats README.md`. Confirm any intervening changes still match the current state below. Stop for unexpected drift, required scope expansion or two failed attempts at a gate. Never use live credentials, network services or real home installs.

## Current state and intent

ShellCheck 0.12 reports 19 SC2337 warnings including bin/brew-sync:200 under pipefail. scripts/lint-toml.py:4 imports tomllib unavailable with system Python 3.9. tests/brew-sync.bats:108 uses `source <(grep ...)` which fails on stock macOS Bash.

## Steps and tests

1. Replace early-closing pipelines with safe inputs, preserving matching semantics. Never suppress warnings. Verify `make shellcheck`.
2. Use the production BREW_SYNC_SOURCE_ONLY hook for short_formula_names. Verify `env PATH=/usr/bin:/bin /opt/homebrew/bin/bats -f short_formula_names tests/brew-sync.bats` on macOS.
3. Prefer compatible Python 3.11+ with explicit PYTHON override, document setup and give an actionable missing-tool message without installing anything. Verify `make toml-lint`.

## Done and maintenance

`make check` and `make install-smoke` must exit zero. Run `git diff --check` and `make check` for integration. Stay compatible with macOS Bash 3.2 and Linux. Keep temporary HOME fixtures isolated as in tests/helpers.bash (`setup_temp_home`). Commit only scoped paths on advisor/dotfiles-improvements with an imperative subject. No push or merge. The reviewer maintains the index.
