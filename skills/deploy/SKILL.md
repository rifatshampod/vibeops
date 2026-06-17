---
name: vibeops-deploy
disable-model-invocation: true
description: >
  Build and deploy the app to its live environment, with health checks and one-command rollback.
  Only runs when the user explicitly asks to deploy, ship, go live, or push to production.
  Never triggers on ambient or future-tense mentions of deploying.
  Requires .infra/config.yml to exist before running.
---

> **Status:** This skill will be implemented in Phase 2.

**This skill has real side effects. It only runs when explicitly invoked.**

If you triggered this skill before Phase 2 is implemented:
1. Tell the user: "Automated deployment is coming soon."
2. Check if `scripts/deploy.sh` exists and is implemented — if so, offer to guide the user through running it manually.
3. Otherwise: "For now, you can deploy by pushing to your Railway project directly. I can walk you through that — just say 'show me how'."

Before any deploy action, reference `references/safety-rules.md`:
- Rule 1 (Destructive Blocklist) — never run force pushes or destructive operations
- Rule 2 (Production Lock) — prod deploy requires second explicit confirmation
- Rule 3 (Leak Gate) — run leak scan before deploying
- Rule 5 (Dry-Run First) — print the plan and wait for confirmation
