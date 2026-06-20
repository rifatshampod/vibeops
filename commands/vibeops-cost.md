---
description: Show the estimated monthly cost of your current setup (read-only)
allowed-tools: Read
---

Current setup (`.infra/config.yml`):
!`cat .infra/config.yml 2>/dev/null || echo "No .infra/config.yml found — this project hasn't been configured yet."`

Using the config above, estimate the monthly hosting cost on Railway and show the breakdown, in plain English. Use these figures:

- Static site (no backend): $0–5/month
- App with no database: $5–10/month
- App + a database: $15–25/month
- App + database + speed layer (cache): $30–40/month
- Full stack (everything): $35–45/month

Always say "roughly" and note these are estimates that vary with usage. Mention that nothing billable ever runs without showing the cost first and waiting for confirmation. If no config exists, tell the user to configure first.
