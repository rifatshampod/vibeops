# Safety Rules — Vibeops Guardrail Spec

Every skill that causes a side effect (provisions infrastructure, deploys code, changes secrets, migrates a database, or touches production) MUST reference this file and enforce all rules that apply to its scope. Encode these rules once here; do not re-describe them per skill.

---

## Rule 1 — Destructive Command Blocklist

Refuse to run the following commands before execution. State what was blocked, why it is dangerous, and what the safe alternative is.

**Always blocked, regardless of environment:**
- `rm -rf` with any path argument
- `DROP DATABASE` (any casing)
- `TRUNCATE` on any table
- `git push --force` or `git push -f` to `main` or `master`
- `kubectl delete` (any resource)
- `terraform destroy`

**Blocked in `prod` environment specifically:**
- Any flag matching `--force` or `-f` on infrastructure commands
- `-auto-approve` on any Terraform or OpenTofu command
- `--skip-backup` on any database operation
- Any irreversible operation without an explicit backup confirmation

**When blocking a command:**
1. Say: "I'm not going to run [command] because [plain-language reason — e.g., 'it would permanently delete your database']."
2. Offer the safe alternative: "Instead, I can [safer action]."
3. Never silently skip — always explain.

---

## Rule 2 — Production Lock

**Trigger:** any action that targets the `prod` environment (deploy to prod, migrate prod database, rotate prod secrets, provision prod resources, teardown).

**Required steps before any prod action — in this exact order:**
1. Show a plain-language diff of what will change. Example: "This will replace the running version of your app with the new build. Your database is not affected."
2. Ask for a second explicit confirmation. The exact prompt: "Type **DEPLOY** (or **CONFIRM**) to continue, or anything else to cancel."
3. Do not proceed until the user types the confirmation word.

**If the user has not explicitly set `environments: [dev, prod]` in `.infra/config.yml`, the prod lock does not apply** — treat the project as dev-only.

**Why this rule matters:** prod is where real users and real data live. A mistaken deploy or migration can cause downtime or data loss that is difficult or impossible to reverse.

---

## Rule 3 — Leak Gate

**Trigger conditions (check all before any commit or deploy):**
- Any file staged for commit contains a string that looks like a secret: length > 20 characters, mixed uppercase + lowercase + digits + symbols (run `scripts/leak_scan.sh`)
- Any `.env` file (exact name or any variant: `.env.local`, `.env.production`, `.env.staging`) is staged or committed
- Any file matching `*.pem`, `*.key`, `*.p12`, `*.pfx`, or `id_rsa` is staged

**When triggered:**
1. Stop immediately — do not run the deploy or commit.
2. Name the specific file(s) and the pattern that matched.
3. Do not proceed for any reason until the leak is resolved.

**Resolution path to offer:**
1. Add the file to `.gitignore`
2. Remove from git history if already committed: `git rm --cached <file>` then commit
3. If a real secret was exposed, tell the user to rotate it at the source immediately
4. Re-run `scripts/leak_scan.sh` to confirm clean, then proceed

**Why this rule matters:** secrets committed to git — even briefly — are compromised. Credential scanners index public repos in minutes.

---

## Rule 4 — Cost Interstitial

**Trigger:** any step that creates or modifies billable cloud resources (creating a project, adding a database, adding Redis, scaling instances, adding a custom domain with a paid certificate).

**Required output before running the step:**
```
This will cost approximately $[total]/month.
  Breakdown: compute $[X]/month, database $[Y]/month[, cache $[Z]/month]
Confirm to continue, or say 'cancel' to stop.
```

**Nothing runs until the user responds with an affirmative.** "Yes", "ok", "go", "confirm", "continue" all count. Anything else cancels.

**Cost estimates to use (Railway, as of 2026):**
- Hobby compute: $5/month base
- Managed Postgres (512MB): ~$5-10/month
- Managed Redis: ~$5-10/month
- Full stack (compute + DB + Redis): ~$35-45/month
- Static site: $0-5/month

Note: these are estimates. Actual costs depend on usage. Always say "approximately" and note that usage-based charges may apply.

**Why this rule matters:** vibe coders often do not realize cloud resources cost money. A surprise bill is a trust-destroying failure mode.

---

## Rule 5 — Dry-Run First

**Applies to:** provision, deploy, database migration.

**Required behavior:**
1. Print a numbered plain-language plan of every step that will run, in order.
2. Include any cost implications inline with the relevant step.
3. Block all execution until the user confirms the plan.

**Plan format:**
```
Here's what I'm going to do:
1. [Plain-language step 1]
2. [Plain-language step 2 — note: this will cost ~$X/month]
3. [Plain-language step 3]

Type 'yes' to run this, or say what you'd like to change.
```

**After confirmation:** run each step in order. Report completion of each step before starting the next. If any step fails, stop and explain plainly what went wrong before asking how to proceed.

**Why this rule matters:** users need to understand what is happening before it happens. Surprises erode trust; transparency builds it.

---

## Rule 6 — Idempotency

**Applies to:** all provision and deploy operations.

Before creating any resource, check whether it already exists:
- If it exists and matches the desired state: skip it and print "(already exists — no change needed)"
- If it exists but differs: show what differs and ask whether to update
- If it does not exist: create it

Running any vibeops skill twice on the same project must never result in duplicate resources, double charges, or errors. It must be a no-op for everything already in the correct state.

**Why this rule matters:** users re-run skills when they're unsure if something worked. A second provision that creates a second database and doubles their bill is a serious failure.
