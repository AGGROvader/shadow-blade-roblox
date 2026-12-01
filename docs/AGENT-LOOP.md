# Agent loop

A GitHub-hosted reviewer/polisher for Shadow Blade. The loop is:

1. GitHub's runner reviews a commit against the design spec (docs/DESIGN.md)
   using GitHub Models' free tier and files the critique as an issue.
2. Navi's builder agents fix from that issue.
3. Re-run the workflow to re-review.

No paid API key is needed. The repo is public, so Actions minutes are free.
GitHub Models' free tier has rate limits — if a run hits one, it waits 60s,
retries once, then fails soft; just re-run it later.

## Run it

Actions tab → "Agent loop" → Run workflow.

- `target`: commit SHA to review (default: HEAD, the latest commit).
- `scope`: paths to review (default: src/).

The workflow opens an issue titled `Agent review: <short SHA>` with the
label `agent-review`. The issue body ends with the model used and a note that
it is an automated review.

## Setup (owner's hand only)

The workflow needs a token to call GitHub Models. The token value must never
go through chat — create it in GitHub's own UI:

1. GitHub → Settings → Developer settings → Personal access tokens →
   Fine-grained tokens → Generate new token.
2. Under "Repository access", pick the shadow-blade-roblox repo (or all repos).
3. Permissions → GitHub Models: Read-only (or the "models" permission).
4. Generate → copy the token.
5. Repo → Settings → Secrets and variables → Actions → New repository secret.
6. Name: `GH_MODELS_TOKEN`. Paste the token. Save.

Without the secret, the workflow fails fast with:

`GH_MODELS_TOKEN secret is not set — see docs/AGENT-LOOP.md for setup`

## Free-tier limits

- GitHub Actions minutes are free on public repos.
- GitHub Models free tier is rate-limited; the workflow retries once after 60s
  on a 429, then fails soft.
- The workflow is manual-only (workflow_dispatch). No schedule, no push/PR
  trigger.
