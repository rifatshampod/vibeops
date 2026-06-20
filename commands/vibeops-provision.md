---
description: Create the cloud infrastructure your app needs (shows cost first)
disable-model-invocation: true
---

Invoke the `vibeops-provision` skill to create the cloud infrastructure described in `.infra/config.yml` — hosting, database, and cache if needed. Honor the full flow: show the monthly cost estimate and wait for confirmation (Rule 4), print the dry-run plan and wait for "yes" (Rule 5), and check what already exists before creating anything so nothing is duplicated (Rule 6). Do not bypass any gate.
