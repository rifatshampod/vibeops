---
name: vibeops-provision
disable-model-invocation: true
description: >
  Create and set up all the cloud infrastructure an app needs — hosting environment, database,
  and cache — according to the project's .infra/config.yml. Only runs when the user explicitly
  asks to provision or set up infrastructure. Never triggers on ambient mentions of provisioning.
  Requires .infra/config.yml to exist before running.
---

> **Status:** This skill will be implemented in Phase 4.

**This skill has real side effects and costs money. It only runs when explicitly invoked.**

If you triggered this skill before Phase 4 is implemented:
1. Tell the user: "Automatic provisioning is coming soon."
2. Offer to guide them through manual Railway setup: "I can walk you through setting up your Railway project manually — it only takes a few minutes. Want me to do that?"

Before any provisioning action, reference `references/safety-rules.md`:
- Rule 4 (Cost Interstitial) — print cost estimate and wait for confirmation
- Rule 5 (Dry-Run First) — print the full plan before running anything
- Rule 6 (Idempotency) — check if resources already exist before creating
