# Render Platform Reference

> **Status:** Full Render support is coming in a future phase. Railway is the recommended and fully supported platform right now.
>
> Load this file when `host: render` in `.infra/config.yml`.

---

## Quick Notes for Now

If you need to use Render today, here are the essentials. The guided vibeops workflow (provision, deploy, rollback) will work automatically once full Render support is added.

---

## Pricing Reality (as of 2026)

| Plan | Cost | Notes |
|---|---|---|
| Free tier | $0 | Web services spin down after 15 minutes of inactivity. Cold start = 30–60s delay |
| Starter | $7/month per service | Always-on, no cold starts |
| Managed Postgres | $7/month (256MB) | Free tier available (limited) |
| Redis | Requires paid plan | No free Redis on Render |

A realistic full-stack app (compute + DB + Redis) on Render: ~$25–40/month.

---

## Authentication

```bash
# Install Render CLI
npm install -g @render-cli

# Login
render login
# or use an API key from: Dashboard → Account Settings → API Keys
```

---

## Manual Deployment Steps (until full support is added)

1. **Create a Web Service** — Render Dashboard → "New" → "Web Service" → connect your GitHub repo
2. **Set build command** — from your `.infra/config.yml` → `stack.build`
3. **Set start command** — from `.infra/config.yml` → `stack.start`
4. **Add Postgres** — Dashboard → "New" → "PostgreSQL"
5. **Add Redis** — Dashboard → "New" → "Redis" (requires paid plan)
6. **Set environment variables** — Dashboard → your service → "Environment" tab

---

## What's Coming

When full Render support is added, vibeops will handle:
- Automated service creation via Render API
- Environment variable management
- Health-check-gated deploys
- One-command rollback
- Custom domain setup

Until then, use Railway for the full guided experience, or follow the manual steps above for Render.
