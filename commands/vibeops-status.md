---
description: Show your current setup and what's deployed (read-only)
allowed-tools: Read, Bash(railway:*)
---

Current setup (`.infra/config.yml`):
!`cat .infra/config.yml 2>/dev/null || echo "No .infra/config.yml found — this project hasn't been configured yet."`

Using the config above, give the user a short, plain-English summary of their setup: the app name, what's included (hosting, database, cache, domain), which environments are active, and the estimated monthly cost. If a config exists and the Railway CLI is available, you may also run `railway status` to show what's currently deployed.

This is read-only — never change anything, never deploy, never reveal secret values. If no config exists, tell the user to run `/vibeops-configure` (or just say "set up hosting") to get started.
