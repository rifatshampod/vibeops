---
description: Show all vibeops commands, the lifecycle, and the safety phrases
disable-model-invocation: true
---

Show the user this reference card, exactly as written below (it's a quick-reference, not a task to act on):

---

**Vibeops — your app, online, in plain English.**

Just say what you want — "put my app online", "my site is down", "add a payments table" — and vibeops routes to the right step. Or use a command directly:

**Getting live (in order):**
- `/vibeops` — start here; figures out the right next step
- `/vibeops-assess` — what does my app need? (read-only)
- `/vibeops-configure` — set up / change my hosting
- `/vibeops-secrets` — set my keys & passwords safely
- `/vibeops-provision` — build the cloud infrastructure 🔒
- `/vibeops-deploy [dev|prod]` — ship it 🔒
- `/vibeops-domain [domain]` — use my own web address

**Anytime:**
- `/vibeops-status` — what's my setup & what's deployed?
- `/vibeops-cost` — what am I paying?
- `/vibeops-db` — change my database safely
- `/vibeops-doctor` — something's broken, fix it
- `/vibeops-rollback [dev|prod]` — undo the last deploy
- `/vibeops-teardown` — delete everything, stop billing 🔒

🔒 = only runs when you ask explicitly. Costs money or can't be undone.

**Safety words you'll type:**
- `DEPLOY` — to confirm pushing to your live site
- `DELETE EVERYTHING` — to confirm a teardown (after typing your app name first)

Nothing that costs money or touches your live site happens without your confirmation.

---
