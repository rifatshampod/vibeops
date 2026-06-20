---
description: Diagnose and fix a broken or misbehaving deployment
---

Invoke the `vibeops-doctor` skill to diagnose a broken deployment. Run the fixed triage runbook in order — app version, dependencies, secrets, database/cache connectivity, ports/health, recent logs — report findings in plain English, then propose the single most likely fix and apply it only after the user confirms. Never run destructive commands as part of diagnosing.
