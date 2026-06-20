---
description: Run database migrations and schema changes safely
---

Invoke the `vibeops-db` skill to run a database migration or schema change. Run on the testing environment first, remind about backups, and block destructive changes (dropping tables or columns) on the live database unless the user explicitly confirms. Always go through the safe-migrate script — never run a raw migration command, and never construct a destructive statement yourself.
