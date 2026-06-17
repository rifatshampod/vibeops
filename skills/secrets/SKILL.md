---
name: vibeops-secrets
description: >
  Collect and securely set the environment variables and secrets an app needs, and check the
  project for accidentally exposed secrets. Use before any deploy, or whenever the user mentions
  API keys, passwords, tokens, .env files, or says 'it works locally but not deployed'.
  Also triggers on: "my app can't connect", "where do I put my API key", "secret", "credentials".
---

> **Status:** This skill will be implemented in Phase 2.

If you triggered this skill, the user is ready to set up their secrets. For now:

1. Check if `skills/secrets/SKILL.md` has been fully implemented (it will have a full body if so).
2. If not yet implemented, tell the user: "Secret management is coming soon. For now, you can set environment variables directly on your Railway or Render dashboard. I can guide you through that manually — just say 'show me how'."

Reference `references/safety-rules.md` Rule 3 (Leak Gate) before handling any secrets.
