# CLAUDE.md — ci

General rules for every project (branches and PRs, worktrees, no twins, repos in `~`, secrets) live in `~/CLAUDE.md`. What this repository is and how a consumer calls it: `README.md`.

## Rules

- Every `uses:` is pinned to a full commit SHA with the version in a comment; CI fails otherwise. Before a commit: `scripts/check.sh` (what the `lint` job runs).
- A piece moves in only when at least two repositories run it the same way, and is deleted from each of them in the PR that starts calling it.
- `secrets/` stays a composite action: the consumers' required check is named `secrets`, and a reusable workflow would rename it.
- A change a consumer must react to (an input, a job name, a permission) is a major version; consumers pin by commit, so nothing reaches them before their own bump.
- Public, MIT, in English; kept off the showcase like botkit — no row in `~/morgunovtech/projects.json`, no card on the site, no pin.
- Nothing lives outside the repo but the SonarQube Cloud project the README names: no deploy, no secrets.
