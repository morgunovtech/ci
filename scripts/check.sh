#!/usr/bin/env bash
# What CI's `lint` job runs, and what to run before a commit: every workflow and
# action file parses as YAML, and every `uses:` names a full commit SHA (a local
# `./` action aside).
set -euo pipefail
cd "$(dirname "$0")/.."

ruby -ryaml -e 'ARGV.each { |f| YAML.load_file(f); puts "ok #{f}" }' \
  .github/workflows/*.yml .github/dependabot.yml secrets/action.yml

bad=$(grep -rnE '^[[:space:]]*-?[[:space:]]*uses:[[:space:]]' .github secrets \
  | grep -vE 'uses:[[:space:]]+\./' \
  | grep -vE '@[0-9a-f]{40}([[:space:]]|$)' || true)
if [ -n "$bad" ]; then
  echo "$bad"
  echo "pin every action to a full commit SHA"
  exit 1
fi
echo "ok every action is pinned to a commit"
