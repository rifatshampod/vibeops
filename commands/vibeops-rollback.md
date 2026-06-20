---
description: Revert your live app to the previous deployment in one step
argument-hint: [dev|prod]
---

The user wants to roll back a deployment$ARGUMENTS. Use the `vibeops-deploy` skill's rollback path: run `scripts/rollback.sh` (via `${CLAUDE_PLUGIN_ROOT}`) to revert to the pinned previous deployment.

Relay the script's confirmation prompt verbatim (the user types ROLLBACK to continue) — never pre-confirm. After rollback, the script health-checks the restored version; report success or failure plainly. If no previous deployment is pinned, tell the user to roll back from the platform dashboard instead.
