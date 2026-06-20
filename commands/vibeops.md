---
description: Get your app online — vibeops figures out the right step automatically
argument-hint: [what you want to do]
---

The user invoked vibeops. Invoke the `vibeops` router skill to figure out what they need based on their request and the current state of their project (whether `.infra/config.yml` exists yet), then route to the correct sub-skill.

User's request: $ARGUMENTS

Follow the router's logic exactly. Never expose infrastructure jargon, never perform a side-effecting action directly from the router, and honor every safety gate in the sub-skill you route to.
