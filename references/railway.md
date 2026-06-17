# Railway Platform Reference

Load this file when `host: railway` in `.infra/config.yml`. This is the authoritative recipe for all Railway operations in vibeops.

---

## Pricing Reality (as of 2026)

**There is no permanent free tier.** New accounts get $5 trial credit.

| Plan | Base cost | Typical full-stack (compute + DB + Redis) |
|---|---|---|
| Hobby | $5/month + usage | ~$35–45/month |
| Pro | $20/month + usage | ~$50–60/month |

Usage rates: compute ~$0.000463/vCPU-minute, memory ~$0.000231/GB-minute.

- Managed Postgres (512MB): ~$5–10/month
- Managed Redis: ~$5–10/month
- Static site only: $0–5/month

**Always show these estimates before any provisioning action.** See `references/safety-rules.md` Rule 4 (Cost Interstitial).

---

## Authentication

```bash
# Browser-based login (recommended)
railway login

# Confirm who you're logged in as
railway whoami

# Token-based auth (for CI/CD or scripting)
export RAILWAY_TOKEN=your_token_here
```

If `railway: command not found`, install first:
```bash
npm install -g @railway/cli
# or
curl -fsSL https://railway.com/install.sh | sh
```

---

## Project Setup

```bash
# Create a new project (interactive)
railway init

# Link to an existing Railway project
railway link

# Show the currently linked project and environment
railway status
```

Railway projects contain one or more **services** (your app, its database, its cache). Each service can have multiple **environments** (dev, production).

---

## Environments

vibeops uses two environments: `dev` and `production`.

```bash
# Create environments (run once per project)
railway environment create dev
railway environment create production

# Switch active environment for subsequent commands
railway environment dev
railway environment production
```

Always keep `dev` and `production` as separate environments. This is what makes the production lock meaningful.

---

## Managed Postgres

Add a managed Postgres database to your project:

```bash
# Via CLI
railway add --plugin postgresql

# Or: Railway Dashboard → your project → "+ New Service" → "Database" → "PostgreSQL"
```

Once added, Railway automatically injects `DATABASE_URL` as an environment variable into your app. Your app reads this at runtime — you do not hard-code the connection string anywhere.

**Backups:**
- Railway Dashboard → your project → the Postgres service → "Settings" → "Backups"
- Requires Hobby plan or above
- Set to daily backups for any `prod` environment

**To verify the connection string:**
```bash
railway variables --environment dev | grep DATABASE_URL
```

---

## Managed Redis

Add a managed Redis instance:

```bash
# Via CLI
railway add --plugin redis

# Or: Railway Dashboard → "+ New Service" → "Database" → "Redis"
```

Railway injects `REDIS_URL` automatically. Your app reads this at runtime.

---

## Setting Environment Variables (Secrets)

**Never set secrets via `railway up` or in your code.** Always use the CLI or Dashboard.

```bash
# Set a single variable
railway variables set APP_KEY="your-value" --environment dev
railway variables set APP_KEY="your-value" --environment production

# List all variables for an environment
railway variables --environment dev

# Delete a variable
railway variables delete APP_KEY --environment dev
```

vibeops uses `scripts/set_secrets.sh` to automate this. The script reads secret names from `.infra/config.yml` and prompts for values — nothing is written to disk.

---

## Deploying

```bash
# Deploy current directory (blocks until done)
railway up

# Deploy and return immediately (check status separately)
railway up --detach

# Check deployment status
railway status

# Stream live logs
railway logs
railway logs --tail 100
```

After a successful deploy, Railway shows the live URL. You can also get it with:
```bash
railway domain
```

---

## Health Checks

Railway does not run a health check by default. vibeops runs its own:

```bash
# Used internally by deploy.sh
curl -s -o /dev/null -w "%{http_code}" https://<your-app>.up.railway.app/health
# Falls back to root: https://<your-app>.up.railway.app/
```

Ensure your app responds to `GET /` or `GET /health` with a 200–302 status code within 50 seconds of deploy.

---

## Rolling Back

```bash
# Roll back to the previous deployment
railway rollback

# Roll back a specific environment
railway rollback --environment production
```

vibeops pins the previous deployment ID in `.infra/.last_deploy_id` after each successful deploy, so rollback works without going to the dashboard.

**Dashboard rollback:** Railway Dashboard → your project → the app service → "Deployments" tab → click "Rollback" on any listed deployment.

---

## Getting the Live URL

```bash
# Shows the public URL for the current environment
railway domain

# Full status including URL
railway status
```

Custom domains:
- Railway Dashboard → your project → the app service → "Settings" → "Domains" → "Custom Domain"
- Point your DNS CNAME to the value Railway shows
- Railway handles HTTPS automatically (no certificate setup needed)

---

## Connecting to Services Locally

```bash
# Run a command with Railway's environment variables injected (for local dev)
railway run npm start
railway run python manage.py migrate

# Open a shell with Railway env vars
railway shell
```

---

## Troubleshooting

**App won't start:**
1. Check `railway logs` for the error message
2. Confirm `$PORT` is being used — Railway injects the port; apps must listen on `$PORT`, not a hardcoded port

**Database connection fails:**
1. `railway variables --environment dev | grep DATABASE_URL` — confirm the var is set
2. Ensure the database service is in the same project as the app service

**Deployment stuck:**
1. `railway status` — check if deploy is still in progress
2. `railway logs` — look for the first error line (not just the last)

**Secrets not visible to app:**
1. Secrets must be set on the same environment the app is deployed to
2. Restart the service after setting secrets: Railway Dashboard → the service → "Restart"
