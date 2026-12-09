#!/usr/bin/env bash
# What CI's `lint` job runs, and what to run before a commit: every workflow and
# action file parses as YAML, every `uses:` names a full commit SHA (a local
# `./` action aside), and Dependabot watches every directory with an action.
# A new action is a new directory with an action.yml: nothing here changes.
set -euo pipefail
cd "$(dirname "$0")/.."
shopt -s nullglob

# Both spellings of the extension: GitHub runs a .yaml workflow too.
files=(.github/workflows/*.yml .github/workflows/*.yaml */action.yml */action.yaml)
ruby -ryaml -e 'ARGV.each { |f| YAML.load_file(f); puts "ok #{f}" }' .github/dependabot.yml "${files[@]}"

# The SHA is read from the value of `uses:` itself — one in a trailing comment
# does not count.
bad=$(grep -HnE '^[[:space:]]*-?[[:space:]]*uses:[[:space:]]' "${files[@]}" \
  | grep -vE 'uses:[[:space:]]+\./' \
  | grep -vE 'uses:[[:space:]]+[^[:space:]@#]+@[0-9a-f]{40}([[:space:]]|$)' || true)
if [ -n "$bad" ]; then
  echo "$bad"
  echo "pin every action to a full commit SHA"
  exit 1
fi
echo "ok every action is pinned to a commit"

# The directories as YAML reads them, not as they are written: quotes and a
# trailing comment change nothing.
watched=$(ruby -ryaml -e '
  puts YAML.load_file(ARGV[0])["updates"]
    .select { |u| u["package-ecosystem"] == "github-actions" }
    .flat_map { |u| Array(u["directories"]) + Array(u["directory"]) }' .github/dependabot.yml)
for action in */action.yml */action.yaml; do
  dir="/$(dirname "$action")"
  if ! grep -qxF -- "$dir" <<<"$watched"; then
    echo "add ${dir} to directories in .github/dependabot.yml: Dependabot does not see ${action}"
    exit 1
  fi
done
echo "ok Dependabot watches every action directory"
