# 018 — Enforce per-file syntax checks

Planned at `b49cf87` on 2026-12-11. P1 · S · low risk · tests. Requires 017.

## Why this matters

A green target should mean every file parsed. A single zsh invocation treats the remaining paths as script arguments.

Makefile:44 masks intermediate failures and :54 passes modules as arguments to zsh -n.

`Makefile:54` at the planning commit

```
zsh -n $(ZSH_FILES)
```

## Scope and drift check

Only edit `Makefile`, `tests/syntax.bats`. Compare the original code with the working version before making changes.

```sh
git diff --stat b49cf87..HEAD -- Makefile tests/syntax.bats
```

Stop if changes beyond previously reviewed plans invalidate these assumptions, a fix requires other paths, or a check fails twice after a reasonable repair.

## Implementation and regression tests

1. Check each Bash and zsh input separately and propagate failures. Include Bash startup files and the zsh secrets template. Run `make shell-syntax zsh-check`.
2. Use make overrides with broken first/middle and valid last fixtures, plus valid lists. Run `bats tests/syntax.bats`.

## Maintenance

Keep lists in sync with new modules.

Use macOS Bash 3.2 compatible shell code and temporary fixtures like `setup_temp_home` in `tests/helpers.bash`. Keep live credentials, real home installs and network services out of tests.

## Verification and handoff

Each check above must exit zero. Finish with `git diff --check` and `make check`. Commit scoped changes on `advisor/dotfiles-improvements` with an imperative subject. Leave the index to the reviewer and keep the branch local.
