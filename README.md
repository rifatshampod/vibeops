# Vibeops

You built something. You want it online. You don't want to learn DevOps.

Vibeops is a Claude Code skill that handles infrastructure for developers who just want their app live. It makes the decisions a DevOps engineer would make — choosing the right hosting, setting up a database, managing secrets, deploying safely — and asks you questions in plain English, not technical jargon.

---

## Who it's for

- You built an app and want to ship it
- You've never configured a server, and don't want to start now
- You want a safe, guided path from code to live URL

---

## What it does

Vibeops walks you through six steps, one at a time:

1. **Assess** — looks at your project files and tells you what it needs to run (a database? background jobs? email?) and what it'll cost
2. **Configure** — asks you a few plain-English questions and saves your choices
3. **Secrets** — helps you collect and securely set your API keys and passwords
4. **Provision** — creates all the cloud infrastructure your app needs
5. **Deploy** — ships your app to a live URL with health checks and one-command rollback
6. **Doctor** — if something breaks, walks through the most common causes in order

Nothing destructive happens without your explicit confirmation. Production environments require two confirmations. Anything that costs money prints an estimate first.

---

## Default platform

**Railway** — simple, developer-friendly, predictable pricing. A typical fullstack app with a database runs about $35–45/month.

Render is supported as an alternative.

---

## Install

Clone or copy this repo into your Claude Code skills directory:

```bash
git clone https://github.com/rifatshampod/vibeops ~/.claude/skills/vibeops
```

Or from a local copy:
```bash
cp -r /path/to/vibeops ~/.claude/skills/vibeops
```

Restart Claude Code (or start a new session) and the skill is available.

After installing, try:
```
I want to deploy my app
```
or
```
How do I get my project online?
```

Vibeops will take it from there.

---

## Safety

Every dangerous action is blocked by default:

- Database drops, `rm -rf`, force pushes to main — refused outright
- Production deploys — require a second explicit confirmation
- Accidental secret exposure — detected and stopped before any commit or deploy
- Anything that costs money — prints an estimate and waits for your go-ahead

---

## License

MIT — see [LICENSE](LICENSE)
