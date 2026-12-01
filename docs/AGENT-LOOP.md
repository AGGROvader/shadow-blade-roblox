# Agent loop

A GitHub-hosted look & feel reviewer for Shadow Blade. It watches the game
and critiques how it looks and feels — it does not review code. Code
checking code does not help with view or feel, so the agent's job is the
player's eye: layout, juice, pacing, vibe.

The loop is:

1. The builder commits gameplay frames alongside the build. GitHub's
   runner shows the frames to a vision model (GitHub Models' free tier)
   next to the design spec (docs/DESIGN.md) and files the critique as
   an issue.
2. Navi's builder agents fix the feel from that issue.
3. Re-run the workflow with fresh frames to re-review.

No paid API key is needed. The repo is public, so Actions minutes are free.
GitHub Models' free tier has rate limits — if a run hits one, it waits 60s,
retries once, then fails soft; just re-run it later.

## Run it

Actions tab → "Agent loop" → Run workflow.

- `frames`: folder of gameplay frames to review (default:
  `docs/playtest/frames`).
- `context`: design spec to judge against (default: `docs/DESIGN.md`).

The workflow opens an issue titled `Look & feel review: <short SHA>` with
the label `agent-review`. The issue lists the frames reviewed and ends with
the model used and a note that it is an automated visual review.

If the frames folder is missing or empty, the run fails fast with:

`No gameplay frames found in <folder> — commit frames first, see docs/AGENT-LOOP.md`

and makes no API call.

## Frames convention

Frames live in `docs/playtest/frames/*.png`, one frame per moment, named
by the moment they capture:

- `title.png` — title screen
- `combat.png` — mid-fight, combo in progress
- `damage-numbers.png` — damage numbers and crits on screen
- `summon.png` — the spin wheel / blade reveal
- `wave-complete.png` — the post-wave system window card
- `arena-overview.png`, `arena-corridor.png`, … — arena shots from the
  Roblox build (wide view, approach corridors, landmarks)

Rules for frames:

- Portrait phone captures — the game is portrait-only, and the review
  judges what a player sees on a phone.
- Keep each frame under ~1 MB so the review payload stays small.
- The workflow reviews at most 6 frames per run, in filename order; if
  there are more, it says so in the issue and reviews the first 6.
- Only PNGs are picked up (`.png`, case-insensitive).

## How frames get there

Frames are committed by the builder alongside the build — screenshots
taken from the running game, not mockups. The v0.2 arena work produces
the first frames: arena shots from the Roblox build, then combat frames
once the player controller and wave spawner are in. A review run is only
worth doing once the frames show the real game.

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
  on a 429, then fails soft. The vision model is `openai/gpt-4o`.
- The workflow is manual-only (workflow_dispatch). No schedule, no push/PR
  trigger.
