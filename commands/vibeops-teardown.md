---
description: Permanently delete everything and stop all billing (heavily confirmed)
disable-model-invocation: true
---

The user has explicitly asked to tear down their hosted infrastructure. Invoke the `vibeops-teardown` skill.

This is the most destructive action vibeops can take — there is no undo. Honor every gate: confirm intent in plain language first, then require the two separate typed confirmations the script enforces (the app name, then DELETE EVERYTHING), then confirm the user completed the final dashboard deletion step before claiming success. Never skip a gate, never fabricate a one-shot delete command.
