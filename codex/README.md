# Vibeops for OpenAI Codex

Vibeops is the same product here as in Claude Code — **infrastructure for vibe coders**, in plain English, with every risky or costly action gated. This folder is the **Codex adapter**: a set of [Codex skills](https://developers.openai.com/codex/skills) that reuse the exact same shared `scripts/` and `references/` as the Claude Code plugin. There is **one** copy of the bash and the docs; only the skill wrappers differ between runtimes.

If you use Claude Code, see the [top-level README](../README.md) instead — you don't need this folder.

---

## What's in here

```
codex/
├── README.md                         # this file
└── skills/
    ├── vibeops/                       # router — the natural-language entry point
    ├── vibeops-assess/                # read-only: detect stack + recommend
    ├── vibeops-configure/             # interview → writes .infra/config.yml
    ├── vibeops-secrets/               # leak scan + set secrets on the platform
    ├── vibeops-provision/  🔒         # create cloud infra (gated)
    ├── vibeops-deploy/     🔒         # build + deploy with health checks (gated)
    ├── vibeops-db/                    # safe migrations
    ├── vibeops-domain/                # custom domain + TLS
    ├── vibeops-doctor/                # broken-deploy triage runbook
    └── vibeops-teardown/   🔒         # delete everything (gated)
```

Each skill is a folder with:
- `SKILL.md` — the instructions (same content as the Claude skill, ported).
- `agents/openai.yaml` — Codex metadata: display name and the implicit-invocation policy.

The actual work lives in the **shared** `../scripts/` and `../references/` at the repo root — these are not duplicated here.

🔒 = **gated**: `agents/openai.yaml` sets `allow_implicit_invocation: false`. Codex will not auto-run these from an ambient prompt; you must invoke them explicitly (`$vibeops-deploy`, `$vibeops-provision`, `$vibeops-teardown`). This is the Codex equivalent of Claude's `disable-model-invocation: true`.

---

## Prerequisites

- **OpenAI Codex CLI** (or the Codex IDE extension) with skills support.
- **Railway CLI** — `npm install -g @railway/cli`, then `railway login`. Vibeops drives Railway for hosting, databases, secrets, and deploys.
- **Node.js** — for the Railway CLI.
- **bash** — the shared scripts are bash. On Windows, run Codex from Git Bash / WSL so `bash` is available.

---

## Install

Codex discovers skills under `.agents/skills/` (repo-scoped) or `~/.codex/skills/` (personal). Because the Codex skills here **reference the shared scripts by a relative path back to this repo**, the simplest install keeps everything together and points Codex at it.

### Option A — symlink the skills (keeps one source of truth)

From a clone of this repo:

```bash
# Personal, cross-repo install:
mkdir -p ~/.codex/skills
ln -s "$(pwd)/codex/skills/"* ~/.codex/skills/
```

This keeps the skills pointing at this repo's shared `scripts/` and `references/`, so a `git pull` updates both runtimes at once.

> Symlinks need Developer Mode or an elevated shell on Windows — if that's a hassle, use Option B.

### Option B — copy the whole repo and discover in place

Clone the repo somewhere stable and let Codex discover the skills from within it:

```bash
# Repo-scoped: Codex scans .agents/skills upward from the cwd to the repo root.
mkdir -p .agents/skills
ln -s "$(pwd)/codex/skills/"* .agents/skills/    # or copy if symlinks are unavailable
```

If you **copy** instead of symlink, copy the entire repo (not just `codex/`), so each skill's relative path to `../../../scripts/` still resolves.

### Verify

```bash
codex
# then in the session:
/skills        # vibeops + the 9 sub-skills should be listed
$vibeops-assess
```

---

## How the scripts are found (the one Codex gotcha)

Codex does not set a plugin-root variable, and bundled-script discovery is currently unreliable
([openai/codex#9226](https://github.com/openai/codex/issues/9226)). Vibeops sidesteps this: every
script-calling skill body resolves an **absolute** root once, then calls scripts through it.

Each `SKILL.md` instructs the model to:
1. Find the skill's own directory on disk (`SKILL_DIR`).
2. Run the locator: `ROOT="$(bash "$SKILL_DIR/../../../scripts/vibeops_root.sh")"`.
3. Call every shared script as `bash "$ROOT/scripts/<name>.sh" …`.

`scripts/vibeops_root.sh` prefers `$CLAUDE_PLUGIN_ROOT` when present (Claude Code) and otherwise
derives the root from its own location on disk (Codex / manual). That one helper is why the same
scripts serve both runtimes with no per-runtime copies.

If you used **Option A** symlinks into `~/.codex/skills/`, the relative `../../../scripts/` still
resolves through the symlink target back into this repo — that's the point of symlinking rather
than copying just the `codex/skills` subtree.

---

## Using it

Vibeops works the same way it does in Claude Code — talk to it in plain language:

```
$vibeops I built a Next.js app, how do I get it online?
```

The router (`vibeops`) figures out the right step from what you say and whether `.infra/config.yml`
exists yet, then applies the matching sub-skill. You can also invoke a sub-skill directly:

| You want to… | Invoke |
|---|---|
| See what you need + a cost estimate (safe) | `$vibeops-assess` |
| Set up or change your deploy config | `$vibeops-configure` |
| Set secrets / scan for leaks | `$vibeops-secrets` |
| Create the cloud infra (costs money) 🔒 | `$vibeops-provision` |
| Build and deploy 🔒 | `$vibeops-deploy` |
| Run a safe migration | `$vibeops-db` |
| Point a custom domain | `$vibeops-domain` |
| Diagnose a broken deploy | `$vibeops-doctor` |
| Delete everything, stop billing 🔒 | `$vibeops-teardown` |

The 🔒 gated skills must be invoked explicitly — Codex won't pick them up from an ambient mention.

---

## Safety — identical to Claude Code

The six guardrails live in the shared `../references/safety-rules.md` and apply unchanged here:
destructive-command blocklist, production lock, leak gate, cost interstitial, dry-run first, and
idempotency. Gated skills additionally require explicit invocation in Codex via
`allow_implicit_invocation: false`. Secret **values** never touch the repo or the model's output —
names only.

---

## Triggering tests

`../evals/codex-evals.json` mirrors the Claude trigger tests for the Codex side, and records which
cases should auto-select (implicit) vs. require `$skill-name` (explicit, for the gated skills) vs.
fire nothing (ambient/future-tense prompts).
