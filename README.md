# ci

The CI pieces every morgunovtech repository runs the same way, written once. A repository calls them from its own workflows, pinned to a commit of this one, instead of keeping a copy that drifts.

| Piece | What it does | How it is called |
|---|---|---|
| [`secrets/`](secrets/action.yml) | Checks out the whole history and scans it with [gitleaks](https://github.com/gitleaks/gitleaks-action): a token that reached a commit fails the PR | a step of the repository's own `secrets` job |
| [`dependabot-automerge.yml`](.github/workflows/dependabot-automerge.yml) | Sets a minor or patch Dependabot PR to squash-merge once the required checks pass; a major stays for a human | a reusable workflow |

## Use

The secrets scan is a composite action, not a reusable workflow, on purpose: the job stays in the calling repository under its own name — `secrets` is a required check there, and a reusable workflow would rename it to `secrets / …`.

```yaml
jobs:
  secrets:
    name: secrets
    # The action lists the PR's commits through the API; the default token
    # cannot read pull requests.
    permissions:
      contents: read
      pull-requests: read
    runs-on: ubuntu-latest
    steps:
      - uses: morgunovtech/ci/secrets@<commit> # vX.Y.Z
```

The auto-merge is a whole workflow, `.github/workflows/dependabot-automerge.yml` of the repository:

```yaml
name: Dependabot auto-merge
on: pull_request
permissions:
  contents: write
  pull-requests: write
jobs:
  automerge:
    uses: morgunovtech/ci/.github/workflows/dependabot-automerge.yml@<commit> # vX.Y.Z
```

It is safe only where `main` is protected with the CI checks required (without that rule `--auto` merges at once, before CI runs), where CI covers what a bump can break, and with Settings → General → «Allow auto-merge» on.

## Rules

- **Pinned by commit.** A consumer names a full commit SHA with the version in a comment, as it does for every other action; Dependabot's `github-actions` ecosystem moves the pin. Every `uses:` in this repository is pinned the same way (CI checks it).
- **A piece moves in when at least two repositories run it the same way,** and leaves each of them in the PR that starts calling it: no copy stays behind.
- **Nothing project-specific.** Tests, linters, builds and deploys stay in the repository they belong to.
- **Versions.** SemVer tags `vX.Y.Z`; a change that a consumer must react to (a new input, a renamed job, a permission it has to grant) is a major.

## Check

```bash
# what CI runs besides gitleaks over the history: the YAML parses, every action is pinned to a commit
ruby -ryaml -e 'ARGV.each { |f| YAML.load_file(f); puts "ok #{f}" }' .github/workflows/*.yml .github/dependabot.yml secrets/action.yml
grep -rnE 'uses:' .github secrets
```

## What it creates outside the repo

Nothing: no deploy, no secret, no hosted project. To remove it, move the steps back into each consumer's workflows, then delete the repository on GitHub and its row in `~/PROJECTS.md`.

## License

[MIT](LICENSE)
