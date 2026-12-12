# 021 — Protect profile writes

Planned at `b49cf87` on 2026-12-11. P1 · S · medium risk · safety. Requires 017.

## Why this matters

A shell redirection can truncate an unrelated file through a symlink. Reject unsupported state before beginning the install.

install.sh:822 redirects into profile after changing HOME.

`install.sh:822` at the planning commit

```
printf '%s\n' "$DOTFILES_PROFILE" >"$HOME/.config/dotfiles/profile"
```

## Scope and drift check

Only edit `install.sh`, `bin/lib/symlinks.sh`, `tests/install-profiles.bats`. Compare the original code with the working version before making changes.

```sh
git diff --stat b49cf87..HEAD -- install.sh bin/lib/symlinks.sh tests/install-profiles.bats
```

Stop if changes beyond previously reviewed plans invalidate these assumptions, a fix requires other paths, or a check fails twice after a reasonable repair.

## Implementation and regression tests

1. Preflight nonregular and linked profile paths even with explicit flags before changes. Save regular state atomically using a sibling temp as in install.sh:531. Preserve preview, missing state and explicit invalid-content repair. Run `bash -n install.sh`.
2. Test symlink, dangling link, directory and unchanged sentinel/links on rejection. Run `bats tests/install-profiles.bats`.

## Maintenance

Respect ordinary redirected XDG config roots.

Use macOS Bash 3.2 compatible shell code and temporary fixtures like `setup_temp_home` in `tests/helpers.bash`. Keep live credentials, real home installs and network services out of tests.

## Verification and handoff

Each check above must exit zero. Finish with `git diff --check` and `make check`. Commit scoped changes on `advisor/dotfiles-improvements` with an imperative subject. Leave the index to the reviewer and keep the branch local.
