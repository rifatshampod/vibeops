---
description: Build and deploy your app to its live environment
argument-hint: [dev|prod]
disable-model-invocation: true
---

Invoke the `vibeops-deploy` skill to build and deploy this project$ARGUMENTS.

Follow its full flow exactly — the leak gate, the dry-run plan, and the production confirmation (the user must type DEPLOY before anything reaches their live site) must all be honored. Do not bypass any safety gate. On failure, the skill auto-rolls-back; report it plainly.
