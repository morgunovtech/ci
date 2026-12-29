# ci

The CI pieces every morgunovtech repository runs the same way, written once. A repository calls them from its own workflows, pinned to a commit of this one, instead of keeping a copy that drifts.

| Piece | What it does | How it is called |
|---|---|---|
| [`secrets/`](secrets/action.yml) | Checks out the repository with its history and runs [gitleaks](https://github.com/gitleaks/gitleaks-action) over the commits of the push or the pull request (the action's own range: first-parent, merges skipped); a token in one of them fails the check | a step of the repository's own `secrets` job |
| [`dependabot-automerge.yml`](.github/workflows/dependabot-automerge.yml) | Sets a Dependabot PR to squash-merge once the required checks pass, when every update in it is a patch or a minor; a major, or an update of unknown size, stays open for a human | a reusable workflow |
| [`ds-sync.yml`](.github/workflows/ds-sync.yml) | For a service that keeps copies of the [morgunov.tech family layer](https://s.morgunov.tech/ds/v1/USAGE.md): runs the repository's `node scripts/ds-sync.mjs --write`, and when a copy or a `?v=` pin moved, pushes the branch `ds-sync`, opens one PR (the title cut to 200 characters) and starts the repository's CI on it; a PR that moves only the layer's guide merges by itself once the required checks pass, any other waits for a human | a reusable workflow |
| [`visual.yml`](.github/workflows/visual.yml) | For a service that keeps a copy of the family kit's `scripts/shots.mjs`: takes a full-page picture of every page its `ds.json` lists and keeps them seven days as the run's artifact `shots`; where the repository's variable `ARGOS_UPLOAD` is `true`, uploads them to Argos, which compares them with `main` | a reusable workflow |
| [`claude-fix.yml`](.github/workflows/claude-fix.yml) | For a site that TofsDevOps watches: Claude Code fixes one finding of its audit with a read-only token, and a second job without Claude commits the change to `claude-fix/<code>-<run id>` and pushes it; no pull request, nothing under `.github/` | a reusable workflow |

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

The action has one input, `token` — the token gitleaks reads the pull request's commits with; the job's own `github.token` by default.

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

It is safe only where `main` is protected with the CI checks required (without that rule `--auto` merges at once, before CI runs), where CI covers what a bump can break, and with «Allow auto-merge» and «Allow squash merging» on in Settings → General.

A major update, or one whose size Dependabot does not name, is never merged by this workflow, and an auto-merge already set on such a PR is switched off. In a group one major holds the whole PR: give the group `update-types: [minor, patch]` in `dependabot.yml`, so that majors come in PRs of their own.

The merge is made with the workflow's own token, and GitHub starts no workflow for what that token does: the squash commit on `main` gets no `push` run. What a repository does on a push to `main` — CI on `main`, an image build, a deploy from Actions — does not happen after an auto-merge; a deploy that watches the branch itself (Cloudflare Pages, Railway) still does.

The layer sync is a whole workflow too, `.github/workflows/ds-sync.yml` of the repository — the schedule stays with the caller:

```yaml
name: DS sync
on:
  schedule:
    - cron: '40 6 * * 1'
  workflow_dispatch:
permissions:
  contents: write
  pull-requests: write
  actions: write
jobs:
  sync:
    uses: morgunovtech/ci/.github/workflows/ds-sync.yml@<commit> # vX.Y.Z
    secrets:
      DS_SYNC_TOKEN: ${{ secrets.DS_SYNC_TOKEN }}
```

The repository has `ds.json` and `scripts/ds-sync.mjs` (a copy of the layer's own tool), and a CI workflow with a `workflow_dispatch` trigger — `ci.yml`, or the one named in the `ci-workflow` input. The PR is opened either with the default token, which needs «Allow GitHub Actions to create and approve pull requests» (Settings → Actions → General), or with a fine-grained PAT in the repository's `DS_SYNC_TOKEN` secret (contents and pull requests: write); without both the run fails at the PR, with the branch already pushed. A human merges the PR: the page changes its look or its server code. The one exception is a PR that moves only the layer's guide, `ds/v1/USAGE.md`, and its hash in `ds.json`: no page loads it and no server runs it, so the PR is set to squash-merge once the required checks pass. That needs «Allow auto-merge» and «Allow squash merging» (Settings → General) and required checks on the default branch; without required checks such a PR waits for a human too.

The pictures of the pages are a whole workflow too, `.github/workflows/visual.yml` of the repository — the triggers and the concurrency stay with the caller:

```yaml
name: Visual
on:
  push:
    branches: [main]
  pull_request:
permissions:
  contents: read
# A new push to a PR makes the pictures of the previous one useless; on main
# every commit keeps its own (the group is the commit).
concurrency:
  group: visual-${{ github.event.pull_request.number || github.sha }}
  cancel-in-progress: true
jobs:
  shots:
    uses: morgunovtech/ci/.github/workflows/visual.yml@<commit> # vX.Y.Z
```

The repository has `ds.json` with a `shots` key and `scripts/shots.mjs` (a copy of the kit's own tool). The check is named `shots / shots`; it is not meant to be a required one. `gh run download <run id> -n shots` fetches the pictures.

The comparison with `main` by [Argos](https://argos-ci.com) is off until the calling repository's Actions variable `ARGOS_UPLOAD` is `true`; it needs an Argos project linked to that repository, the Argos GitHub App installed on it and the project's setting «Enable tokenless authentication». There is no secret: Argos looks up the workflow run in progress, which is the caller's. Do not grant `id-token: write` in the caller — the Argos CLI would switch to OIDC, which such a project has off.

The Claude fix is a whole workflow too, `.github/workflows/claude-fix.yml` of a site's repository. TofsDevOps starts it from its «🤖 Починить с Claude» button with five inputs — the address, the finding's code and headline, what its audit saw and the steps it would give a human — so the file name and the inputs are fixed:

```yaml
name: Claude fix
on:
  workflow_dispatch:
    inputs:
      url: { type: string, required: true }
      code: { type: string, required: true }
      title: { type: string, required: true }
      found: { type: string, required: false }
      steps: { type: string, required: false }
permissions:
  contents: write
jobs:
  fix:
    uses: morgunovtech/ci/.github/workflows/claude-fix.yml@<commit> # vX.Y.Z
    with:
      url: ${{ inputs.url }}
      code: ${{ inputs.code }}
      title: ${{ inputs.title }}
      found: ${{ inputs.found }}
      steps: ${{ inputs.steps }}
    secrets:
      ANTHROPIC_API_KEY: ${{ secrets.ANTHROPIC_API_KEY }}
```

Two jobs. In `fix`, Claude Code (`anthropics/claude-code-action`, the model in the `model` input, Sonnet by default) reads the repository's `CLAUDE.md` and `AGENTS.md`, makes the change and runs the repository's checks; the job's token can only read (`contents: read`), because the action hands its token to everything Claude runs. What changed leaves the job as a patch — an artifact of the run, kept for a day; a change under `.github/` fails the job before the upload. `push`, with no Claude in it, applies the patch to the same commit, commits it to `claude-fix/<code>-<run id>` and pushes; a change under `.github/` — an edit, a new file, a file moved out — is refused. The caller's `contents: write` is what `push` uses. It opens no pull request: one opened with the workflow's own token would start no CI, so TofsDevOps opens it with its own token once the run is green. No branch means nothing to change in the repository, and the run's summary says why. A human merges the PR. The repository needs the secret `ANTHROPIC_API_KEY`; each run spends API tokens and Actions minutes.

## Rules

- **Pinned by commit.** A consumer names a full commit SHA with the version in a comment, as it does for every other action; Dependabot's `github-actions` ecosystem moves the pin. Every `uses:` in this repository is pinned the same way (CI checks it).
- **A piece moves in when at least two repositories run it the same way,** and leaves each of them in the PR that starts calling it: no copy stays behind.
- **Nothing project-specific.** Tests, linters, builds and deploys stay in the repository they belong to.
- **Versions.** SemVer tags `vX.Y.Z`; a change that a consumer must react to (a new input, a renamed job, a permission it has to grant) is a major.

## Check

```bash
scripts/check.sh
```

What CI's `lint` job runs: the YAML parses, every action is pinned to a commit, and every directory with an `action.yml` is in `.github/dependabot.yml`. The `secrets` job is the action itself, run on this repository.

## What it creates outside the repo

- SonarQube Cloud: the project `morgunovtech_ci`. The service's GitHub App analyses every repository of the account by itself; there is no config and no token in the repo. Teardown: delete the project on sonarcloud.io.

Nothing else: no deploy, no secret, no hosted project. To remove it, move the steps back into each consumer's workflows, then delete the repository on GitHub, its row in `~/PROJECTS.md` and the SonarQube Cloud project.

## License

[MIT](LICENSE)
