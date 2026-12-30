#!/usr/bin/env bash
# Runs the action's "Run the tests" script as a fork's pull request and as others, with a fake fwci.
set -euo pipefail

dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT

step='.runs.steps[] | select(.name == "Run the tests")'
yq -r "$step | .run" action.yml > "$dir/run.sh"
yq -r "$step | .env | keys | .[]" action.yml > "$dir/env"

printf '#!/bin/sh\necho "fwci ran"\n' > "$dir/fwci"
chmod +x "$dir/fwci"

# check NAME WANT VAR=VALUE... runs the script with the rest of its env empty and looks for WANT.
check() {
  local name=$1 want=$2 got
  shift 2
  # shellcheck disable=SC2046 # one word for each variable
  got=$(env $(sed 's/$/=/' "$dir/env") PATH="$dir:$PATH" WORKFLOW=wf "$@" bash "$dir/run.sh") || got="failed: $got"

  if [[ $got != $want ]]; then
    echo "::error::$name: got \"$got\", want \"$want\""
    exit 1
  fi
}

skipped='::notice *'

check "a fork without a login" "$skipped" FORK=true
check "a fork with a token" "fwci ran" FORK=true FWCI_TOKEN=token
check "a fork with an email and password" "fwci ran" FORK=true FWCI_EMAIL=ci FWCI_PASSWORD=secret
check "a fork's run on this runner" "fwci ran" FORK=true LOCAL=true
check "the repository itself without a login" "fwci ran" FORK=false
