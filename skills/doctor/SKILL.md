---
name: vibeops-doctor
description: >
  Diagnose and fix a broken or misbehaving deployment by checking the most common causes in
  order. Use whenever the user says the app is down, broken, erroring, won't start, showing
  a blank page, or 'works locally but not in production'.
  Also triggers on: "500 error", "502 bad gateway", "app crashed", "deployment failed",
  "can't connect", "logs show error", "my site is down".
---

> **Status:** This skill will be implemented in Phase 3.

**Even before full implementation, run this triage runbook manually:**

## Triage runbook (run in this exact order)

1. **Runtime version** — does the platform runtime match what the app was built with? (e.g., Node 18 locally but Node 20 on Railway?)
2. **Dependencies** — did `npm install` / `composer install` / `pip install` run successfully on the platform? Check build logs.
3. **Environment variables / secrets** — are all required secrets set on the platform? A missing `APP_KEY`, `DATABASE_URL`, or similar is the #1 cause of "works locally, broken deployed."
4. **Database and cache connectivity** — can the app reach its database? Is the connection string correct? Is the database running?
5. **Ports and health endpoint** — is the app listening on the port the platform expects? Railway uses `$PORT` by default. Is there a `/health` or `/` endpoint that responds?
6. **Recent logs** — what do the last 50 lines of logs say? Look for the first ERROR line, not just the last one.

Report findings in plain language. Propose a fix. Apply only after user confirmation. If the fix is a redeploy or migration, route to `vibeops-deploy` or `vibeops-db`.
