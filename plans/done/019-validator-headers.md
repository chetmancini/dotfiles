# 019 — Protect validator headers

Planned at `b49cf87` on 2026-12-11. P1 · S · low risk · security. Requires 017.

## Why this matters

Header values can appear in process listings. Treat captured credentials as exposed and rotate them if capture is confirmed.

bin/validate-api-keys:165 forwards raw headers to curl.

`bin/validate-api-keys:165` at the planning commit

```
if ! code=$(curl -sS --max-time "$TIMEOUT" -o "$body_file" -w "%{http_code}" "$@" 2>/dev/null); then
```

## Scope and drift check

Only edit `bin/validate-api-keys`, `tests/validate-api-keys.bats`. Compare the original code with the working version before making changes.

```sh
git diff --stat b49cf87..HEAD -- bin/validate-api-keys tests/validate-api-keys.bats
```

Stop if changes beyond previously reviewed plans invalidate these assumptions, a fix requires other paths, or a check fails twice after a reasonable repair.

## Implementation and regression tests

1. Use stdin for secret headers on all four providers including both fallback paths. Reject line breaks and preserve payloads, masking and HTTP handling. Run `bash -n bin/validate-api-keys`.
2. Test an isolated copy with fake curl, synthetic values, primary and fallback requests, no secrets in arguments or output. Run `bats tests/validate-api-keys.bats`.

## Maintenance

Keep new providers on the same transport.

Use macOS Bash 3.2 compatible shell code and temporary fixtures like `setup_temp_home` in `tests/helpers.bash`. Keep live credentials, real home installs and network services out of tests.

## Verification and handoff

Each check above must exit zero. Finish with `git diff --check` and `make check`. Commit scoped changes on `advisor/dotfiles-improvements` with an imperative subject. Leave the index to the reviewer and keep the branch local.
