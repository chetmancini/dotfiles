#!/usr/bin/env bats

setup() {
    load helpers.bash
    setup_temp_home
    mkdir -p "$HOME/bin"
    # Run a copy so the validator cannot source any local credential files.
    cp "$DOTFILES_DIR/bin/validate-api-keys" "$HOME/bin/"
    cat >"$HOME/bin/curl" <<'STUB'
#!/usr/bin/env bash
set -eu
[[ "$*" != *fixture-private-* ]] || exit 11
url="${!#}"
echo "$url" >>"$HOME/requests"
case "$url" in
    https://api.openai.com/*) expected="Authorization: Bearer $OPENAI_API_KEY" ;;
    https://api.anthropic.com/*) expected="x-api-key: $ANTHROPIC_API_KEY" ;;
    https://api.github.com/*) expected="Authorization: token $GITHUB_TOKEN" ;;
    https://api.smith.langchain.com/*) expected="x-api-key: $LANGCHAIN_API_KEY" ;;
    https://api.tavily.com/*)
        [[ "$*" == *"-d @"* ]] || exit 12
        echo 200
        exit 0
        ;;
    *) exit 13 ;;
esac
[[ "$*" == *"-H @-"* && "$(cat)" == "$expected" ]] || exit 14
case "$url" in
    https://api.anthropic.com/v1/models|*/info) echo 404 ;;
    *) echo 200 ;;
esac
STUB
    chmod +x "$HOME/bin/curl"
    export OPENAI_API_KEY=fixture-private-openai ANTHROPIC_API_KEY=fixture-private-anthropic
    export GITHUB_TOKEN=fixture-private-github TAVILY_API_KEY=fixture-private-tavily
    export LANGCHAIN_API_KEY=fixture-private-langchain
    unset GITHUB_PERSONAL_ACCESS_TOKEN
}

teardown() {
    teardown_temp_home
}

@test "primary and fallback requests send private headers only through stdin" {
    run env PATH="$HOME/bin:/usr/bin:/bin" validate-api-keys --json
    [ "$status" -eq 0 ]
    [[ "$output" != *fixture-private-* ]]
    [[ "$output" == *'"ok": true'* ]]
    [ "$(wc -l <"$HOME/requests")" -eq 7 ]
    grep -q '/v1/messages$' "$HOME/requests"
    grep -q '/api/v1/sessions$' "$HOME/requests"
}

@test "line breaks are rejected before sending or previewing keys" {
    export OPENAI_API_KEY=$'fixture-private-openai\r'
    export GITHUB_TOKEN=$'\nfixture-private-github'
    run env PATH="$HOME/bin:/usr/bin:/bin" validate-api-keys --json
    [ "$status" -eq 1 ]
    [[ "$output" != *fixture-private-* ]]
    python3 -c '
import json, sys
data = json.loads(sys.argv[1])
assert data["failures"] == 2
assert all(data["results"][i]["status"] == "INVALID" for i in (0, 2))
' "$output"
    ! grep -Eq 'openai|github' "$HOME/requests"
}
