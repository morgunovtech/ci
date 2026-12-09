#!/usr/bin/env bash
# What CI's `lint` job runs, and what to run before a commit: every workflow and
# action file parses as YAML, every `uses:` names a full commit SHA (a local
# `./` action aside), and Dependabot watches every directory with an action.
# A new action is a new directory with an action.yml: nothing here changes.
set -euo pipefail
cd "$(dirname "$0")/.."

actions=(*/action.yml)
ruby -ryaml -e 'ARGV.each { |f| YAML.load_file(f); puts "ok #{f}" }' \
  .github/workflows/*.yml .github/dependabot.yml "${actions[@]}"

# The SHA is read from the value of `uses:` itself — one in a trailing comment
# does not count.
bad=$(grep -HnE '^[[:space:]]*-?[[:space:]]*uses:[[:space:]]' .github/workflows/*.yml "${actions[@]}" \
  | grep -vE 'uses:[[:space:]]+\./' \
  | grep -vE 'uses:[[:space:]]+[^[:space:]@#]+@[0-9a-f]{40}([[:space:]]|$)' || true)
if [ -n "$bad" ]; then
  echo "$bad"
  echo "pin every action to a full commit SHA"
  exit 1
fi
echo "ok every action is pinned to a commit"

for action in "${actions[@]}"; do
  dir="/${action%/action.yml}"
  if ! grep -qE "^[[:space:]]*-[[:space:]]+${dir}[[:space:]]*\$" .github/dependabot.yml; then
    echo "add ${dir} to directories in .github/dependabot.yml: Dependabot does not see ${action}"
    exit 1
  fi
done
echo "ok Dependabot watches every action directory"
