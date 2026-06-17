---
name: vibeops-db
description: >
  Run database migrations and schema changes safely, with automatic backups and protection
  against destructive changes in production. Use whenever the user mentions migrations,
  database changes, schema, adding or removing tables or columns, or 'I need to update the database'.
  Also triggers on: "new table", "alter table", "drop column", "run migrations".
---

> **Status:** This skill will be implemented in Phase 3.

If you triggered this skill before Phase 3 is implemented:
1. Tell the user: "Safe database migrations are coming soon as part of vibeops."
2. Offer to guide them manually: "For now, I can help you run migrations carefully by hand. Want me to walk through the steps? First, we'll make sure you have a backup."

**Safety notice:** Before any database operation on `prod`, always:
- Confirm a backup exists (or create one)
- Never run DROP TABLE, DROP COLUMN, or TRUNCATE on production without explicit typed confirmation
- Reference `references/safety-rules.md` Rule 1 (Destructive Blocklist) and Rule 2 (Production Lock)
