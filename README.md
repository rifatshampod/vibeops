<div align="center">

# 🚀 Vibeops

### Ship your app without learning DevOps.

**You built something. You want it online. You don't want to touch a server.**
Vibeops is the DevOps engineer that lives in your terminal — it makes the calls, you answer in plain English.

[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE) [![Works with Claude Code](https://img.shields.io/badge/Claude%20Code-plugin-7C3AED.svg)](https://claude.com/claude-code) [![Works with OpenAI Codex](https://img.shields.io/badge/OpenAI%20Codex-skills-10A37F.svg)](#run-it-in-codex) [![Platform: Railway](https://img.shields.io/badge/deploys%20to-Railway-0B0D0E.svg)](https://railway.app) [![Status](https://img.shields.io/badge/launch%20profile-stable-brightgreen.svg)](#roadmap)

```
/plugin marketplace add rifatshampod/vibeops
/plugin install vibeops@vibeops
```

</div>

---

<!--
  DEMO: A short terminal recording is the single biggest appeal boost here.
  Record one with asciinema (https://asciinema.org) or terminalizer, export a GIF,
  drop it in docs/demo.gif, and replace the block below with:
      <p align="center"><img src="docs/demo.gif" alt="Vibeops demo" width="800"></p>
  Until then, the scripted teaser below stands in.
-->

> **You:** I built a task tracker, how do I put it online?
>
> **Vibeops:** You've built a Next.js app that needs a database. Recommended: the `launch` setup on Railway — roughly **$15–25/month**. Want me to set it up? I'll ask a few quick questions.
>
> **You:** yes
>
> *…a few plain-English questions later…*
>
> **Vibeops:** 🚀 Your app is live! → `https://task-tracker-production.up.railway.app`
> Say "rollback" anytime and I'll revert in one step.

<sub>👉 See the [full walkthrough](#full-walkthrough-start-to-live-url) for every step, including the secret-leak catch and the production safety lock.</sub>

---

## Why it's different

|  | Vibeops |
|---|---|
| 🗣️ **Speaks human** | "Does your app need to remember things between visits?" — never "configure your Postgres connection pool." |
| 🧠 **Decides for you** | Platform, size, database-vs-cache — it makes the senior-engineer call and explains it in one line. |
| 🛡️ **Can't bankrupt or break you** | Costs shown before spending. Live-site changes need a typed confirmation. Destructive commands refused outright. |
| 💾 **Remembers everything** | Your setup lives in one small file — consistent across sessions and machines. |
| 🏁 **Goes the whole way** | From "how do I put this online?" to a live URL, custom domain, daily backups, and one-command rollback. |

<details>
<summary>📖 <strong>Table of contents</strong></summary>

[Who it's for](#who-its-for) · [Install](#install) · [Run it in Codex](#run-it-in-codex) · [Quickstart](#quickstart) · [Full walkthrough](#full-walkthrough-start-to-live-url) · [The lifecycle](#the-lifecycle) · [Slash commands](#slash-commands) · [Every skill](#every-skill-explained) · [How it keeps you safe](#how-it-keeps-you-safe) · [What it costs](#what-it-costs) · [Where your settings live](#where-your-settings-live) · [Platforms](#platforms) · [Troubleshooting](#troubleshooting) · [FAQ](#faq) · [Roadmap](#roadmap) · [Contributing](#contributing) · [License](#license)

</details>

---

## Who it's for

| ✅ **Built for you** | 🚫 **Not for you** |
|---|---|
| You built an app — side project, SaaS, portfolio — and want it online | You want hands-on infra control (Kubernetes, custom Terraform, multi-region) |
| You've never configured a server, and don't want to start | You'd rather drive the platform's raw tooling yourself |
| You want a safe, guided path from "works on my laptop" to "it's live" | Vibeops trades control for not-having-to-think — by design |

---

## Install

Vibeops is a Claude Code **plugin**. The easiest way to install it is from its marketplace.

**Recommended — install as a plugin:**

```
/plugin marketplace add rifatshampod/vibeops
/plugin install vibeops@vibeops
```

That's it — you get the natural-language skill **and** all the `/vibeops-*` slash commands. Run `/help` to see them.

**Alternative — install as a plain skill (no slash commands):**

If you'd rather just drop it in as a skill folder, clone or copy the repo into your skills directory:

```bash
git clone https://github.com/rifatshampod/vibeops ~/.claude/skills/vibeops
```

```bash
cp -r /path/to/vibeops ~/.claude/skills/vibeops
```

Then **restart Claude Code** (or start a new session). You get natural-language triggering, but not the slash commands — those come with the plugin install above.

> **Note:** There is no `claude skills install` command. The plugin install uses `/plugin` inside Claude Code; the skill install is just a folder under `~/.claude/skills/`.

**You'll also want:**

| Thing | Why | Get it |
|---|---|---|
| Claude Code | Vibeops runs inside it | [claude.com/claude-code](https://claude.com/claude-code) |
| A Railway account | The default hosting platform | [railway.app](https://railway.app) |
| Node.js | Needed for Railway's command-line tool (Vibeops installs the tool for you) | [nodejs.org](https://nodejs.org) |

Vibeops will walk you through logging into Railway when the time comes — you don't need to set anything up in advance.

---

## Run it in Codex

Vibeops also runs in **OpenAI Codex** — the same router + 9 skills, reusing the exact same shared scripts and references as the Claude Code plugin. There's **one** copy of the logic; only the thin skill wrappers differ. Full detail lives in [`codex/README.md`](codex/README.md); the short version:

**1. Get the repo and point Codex at the skills.** Codex discovers skills under `~/.codex/skills/` (personal) or `.agents/skills/` (repo-scoped). Symlink so a `git pull` updates both runtimes at once:

```bash
git clone https://github.com/rifatshampod/vibeops
mkdir -p ~/.codex/skills
ln -s "$(pwd)/vibeops/codex/skills/"* ~/.codex/skills/
```

> Symlinks need Developer Mode or an elevated shell on Windows. If that's a hassle, copy the **whole repo** somewhere stable and discover the skills in place — each skill's relative path back to `../../../scripts/` must still resolve, so don't copy just the `codex/skills` subtree. See [`codex/README.md`](codex/README.md) for the copy route.

**2. Verify.** In a Codex session:

```
/skills          # vibeops + the 9 sub-skills should appear
$vibeops-assess
```

**3. Use it** — same plain-language flow as Claude. Talk to the router, or invoke a skill directly:

```
$vibeops I built a Next.js app, how do I get it online?
```

| You want to… | Invoke |
|---|---|
| See what you need + a cost estimate (safe) | `$vibeops-assess` |
| Set up or change your deploy config | `$vibeops-configure` |
| Set secrets / scan for leaks | `$vibeops-secrets` |
| Create the cloud infra (costs money) 🔒 | `$vibeops-provision` |
| Build and deploy 🔒 | `$vibeops-deploy` |
| Run a safe migration | `$vibeops-db` |
| Point a custom domain | `$vibeops-domain` |
| Diagnose a broken deploy | `$vibeops-doctor` |
| Delete everything, stop billing 🔒 | `$vibeops-teardown` |

**Gating works the same, by a different mechanism.** Where Claude uses `disable-model-invocation`, Codex uses `allow_implicit_invocation: false` in each skill's `agents/openai.yaml`. The 🔒 skills (`provision`, `deploy`, `teardown`) never auto-run from an ambient mention — you must invoke them explicitly with `$skill-name`. All six safety guardrails are unchanged: they live in the shared `references/safety-rules.md`.

**Prerequisites:** the Codex CLI (or IDE extension) with skills support, the Railway CLI (`npm install -g @railway/cli`), Node.js, and `bash` (on Windows run Codex from Git Bash or WSL — the shared scripts are bash).

> **One Codex gotcha:** Codex doesn't set a plugin-root variable and its bundled-script discovery is currently unreliable ([openai/codex#9226](https://github.com/openai/codex/issues/9226)). Vibeops works around it: each skill resolves an absolute root once via `scripts/vibeops_root.sh`, then calls scripts through it. You don't have to do anything — it's handled in the skill bodies. Just don't copy only the `codex/skills` folder out of the repo, or the relative path to the shared scripts breaks.

---

## Quickstart

1. Install (above), restart Claude Code.
2. Open your project in Claude Code.
3. Say: **"I want to put my app online."**

That's it. Vibeops takes over from there — it looks at your project, recommends a setup, asks you a handful of plain-English questions, and walks you to a live URL. Every step that matters pauses for your OK.

Other things you can say to start:

> "How do I get this project live?"
> "Is my app ready to deploy?"
> "What do I need to host this?"

---

## Full walkthrough (start to live URL)

Here's what an actual session looks like, start to finish. The app in this example is a Next.js task tracker that uses a database. **You** is what you type; **Vibeops** is what it says back.

### 1. You ask how to ship it

> **You:** I built a task tracker, how do I put it online?

> **Vibeops:**
> **What I found:**
> You've built a Next.js web app (React-based) that needs to remember data between visits.
>
> **Recommended setup:**
> The `launch` setup on Railway — roughly **$15–25/month**. It's the simplest reliable way to host an app like this, and it includes a managed database so you don't have to run one yourself.
>
> **What's included:**
> - Hosting for your app
> - A database — your data is saved and backed up automatically
> - A free web address from Railway while you get started
>
> **Ready to set this up?** I can ask you a few quick questions to lock in the details — just say "yes" or "let's go".

### 2. You answer a few questions (one at a time)

> **You:** yes let's go

> **Vibeops:** What's your app called? (This will be used as its name on the hosting platform.)

> **You:** Task Tracker

> **Vibeops:** I'll use `task-tracker` — does that work?

> **You:** yep

> **Vibeops:** Does your app need to remember things between visits — like user accounts, orders, posts, or any kind of saved data?

> **You:** yes, it saves tasks and users

> **Vibeops:** Got it — I'll include a database. Everything your app saves will be stored and backed up automatically.
>
> Does your app send emails or text messages, or does it do any slow background work — like processing uploads, sending notifications, or running scheduled tasks?

> **You:** no, none of that

> **Vibeops:** No problem — I'll keep the setup simple.
>
> Do you have a web address (like `myapp.com`) you want to use, or are you happy with a free temporary one for now?

> **You:** free one for now

> **Vibeops:** No problem — Railway will give you a free web address while you get started. You can add your own domain later.
>
> Roughly how many people do you expect to be using it when you first launch — just a ballpark?

> **You:** just me and a few friends at first

> **Vibeops:** Based on that, you're looking at roughly **$15–25/month** for the full setup. That includes hosting plus a database.
>
> Is this handling real users and real data right now, or are you still building and testing?

> **You:** real users, I'm launching it

> **Vibeops:** Got it — I'll treat this as a live app. Any changes to your live environment will need an extra confirmation step to keep things safe.
>
> One more thing — I'll need these settings from you before we can go live (not right now, just a heads-up so you can gather them):
> - `DATABASE_URL`
> - `NEXTAUTH_SECRET`
>
> These are things like passwords and keys that we'll set securely in your hosting account. I'll walk you through it.
>
> **Saved.** Your setup is stored in `.infra/config.yml` in your project.

### 3. You set your secrets (and it catches a mistake)

> **You:** ok let's set up my secrets

> **Vibeops:** First I'll quickly scan your project for any keys or passwords that might have been left in your code by accident…
>
> ⚠️ I found what looks like a secret in `.env` — and that file is about to be committed to git. You need to keep that out of git before we go further. I can:
> 1. Add `.env` to your `.gitignore` so it's never committed
> 2. Remove it from git's tracking (your file stays, git just stops watching it)
>
> Want me to do both?

> **You:** yes please

> **Vibeops:** Done — `.env` is now ignored and untracked, and I've created a safe `.env.example` template you can share with teammates. Re-scanned: you're clean.
>
> Now I'll collect the actual values. You'll paste each one, and it goes straight to Railway — nothing is saved on your computer.
>
> Enter value for `DATABASE_URL` (input hidden):

> **You:** *(paste — it doesn't show on screen)*

> **Vibeops:** ✓ `DATABASE_URL` set on Railway (dev). Enter value for `NEXTAUTH_SECRET` (input hidden):

> **You:** *(paste)*

> **Vibeops:** ✓ `NEXTAUTH_SECRET` set. You're ready to deploy.

### 4. It builds the infrastructure (and shows the bill first)

> **You:** set up the infrastructure

> **Vibeops:**
> **This will cost approximately $15–25/month.**
> Breakdown: hosting ~$5–10/month, database ~$5–10/month
>
> Here's what I'm going to do:
> 1. Create your project on Railway: `task-tracker`
> 2. Create a testing environment and a live environment
> 3. Add a database (auto-backed-up daily)
>
> Type `yes` to run this, or say what you'd like to change.

> **You:** yes

> **Vibeops:** Here's what's set up now:
> - Your project: created
> - Testing + live environments: created
> - Your database: created (backed up daily)
>
> Next step: say "deploy" whenever you're ready.

### 5. You deploy — with a live-site safety lock

> **You:** ship it

> **Vibeops:** Here's what I'm going to do:
> 1. Build your app
> 2. Deploy it to your testing environment and check it's working
> 3. Ask your confirmation before pushing to your live site
> 4. Give you the live URL
>
> Type `yes` to run this.

> **You:** yes

> **Vibeops:** Build succeeded. Deployed to testing, health check passed ✓
>
> Now for your live site. This will replace the running version of your app with this new build. Your database is not affected.
>
> Type **DEPLOY** to push to production, or anything else to cancel.

> **You:** DEPLOY

> **Vibeops:** 🚀 Your app is live!
>
> **Live:** https://task-tracker-production.up.railway.app
>
> If anything goes wrong, say "rollback" and I'll revert to the previous version instantly.

### 6. Later — something breaks, and you ask it to fix

> **You:** my site is showing a 500 error

> **Vibeops:** Let me run through the usual suspects in order…
> 1. App version — looks fine ✓
> 2. Dependencies — installed cleanly ✓
> 3. Secrets — ⚠️ found it. Your live site is missing `NEXTAUTH_SECRET` (it's set on testing but not on your live environment).
>
> That's almost certainly the cause. Want me to set that secret on your live environment and redeploy?

> **You:** yes

> **Vibeops:** Done — secret set, redeployed, health check passed. Your site is back up.

That's the whole arc: **how do I ship this → live URL → and a way back when something breaks.** No YAML you had to write, no commands you had to memorize.

---

## The lifecycle

Vibeops is one skill that routes to nine specialists. You never pick which one — you just say what you want, and it figures out the right step from your words and your project's current state.

| Stage | What happens | Say something like… |
|---|---|---|
| **1. Assess** | Looks at your project, tells you what it needs and what it'll cost. Read-only, always safe. | "how do I put this online?" |
| **2. Configure** | Asks a few plain questions, saves your setup. | "set up hosting", "I want to use Railway" |
| **3. Secrets** | Collects your keys/passwords securely, scans for leaks. | "set up my secrets", "where do I put my API key" |
| **4. Provision** | Creates the actual cloud infrastructure (shows the cost first). | "set up the infrastructure" |
| **5. Deploy** | Builds and ships your app to a live URL. | "deploy", "ship it", "go live" |
| **6. Domain** *(optional)* | Points your own web address at your app and confirms the secure connection. | "set up my domain", "point myapp.com at this" |

**And anytime you need them:**

| Skill | What happens | Say something like… |
|---|---|---|
| **Database** | Safely change your database structure, with backups and protection against accidental data loss. | "add a payments table", "run my migrations" |
| **Doctor** | Diagnoses a broken deployment by checking the most common causes in order, then fixes it. | "my site is down", "it's showing a 500 error" |
| **Teardown** | Permanently deletes everything to stop all billing. Heavily confirmed. | "tear this down", "stop paying for this" |

---

## Slash commands

You never *have* to use commands — plain English works everywhere. But if you installed Vibeops as a plugin, every step also has a `/` command for when you want to be explicit. They show up in `/help`, and (because they're plugin commands) Claude Code namespaces them as `/vibeops:...`.

**Getting live:**

| Command | Does |
|---|---|
| `/vibeops [what you want]` | Start here — routes you to the right step automatically |
| `/vibeops-assess` | What does my app need? (read-only) |
| `/vibeops-configure` | Set up or change my hosting |
| `/vibeops-secrets` | Set my keys & passwords safely |
| `/vibeops-provision` 🔒 | Build the cloud infrastructure |
| `/vibeops-deploy [dev\|prod]` 🔒 | Build and ship it |
| `/vibeops-domain [domain]` | Use my own web address |

**Anytime:**

| Command | Does |
|---|---|
| `/vibeops-status` | What's my setup, and what's deployed? (read-only) |
| `/vibeops-cost` | What am I paying? (read-only) |
| `/vibeops-db` | Change my database safely |
| `/vibeops-doctor` | Something's broken — diagnose and fix it |
| `/vibeops-rollback [dev\|prod]` | Undo the last deploy |
| `/vibeops-teardown` 🔒 | Delete everything, stop billing |
| `/vibeops-help` | Show this whole list as a quick card |

🔒 = only runs when you ask explicitly (these cost money or can't be undone). `/vibeops-status`, `/vibeops-cost`, and `/vibeops-help` are quick utilities with no equivalent in plain-language mode — handy for a fast "where am I / what's this costing" check.

---

## Every skill, explained

<details open>
<summary><strong>Assess</strong> — figure out what you need</summary>

**What it does:** Reads your project files and tells you, in plain English, what your app needs to run and roughly what it'll cost. Recommends a setup.

**When it fires:** When you want to ship, host, publish, or "put online" an app — or ask "what do I need" or "is my app ready to deploy". Read-only and safe to run anytime.

**Never:** suggests anything that costs money or changes anything — it's look-only.
</details>

<details>
<summary><strong>Configure</strong> — capture your decisions</summary>

**What it does:** Asks you a handful of simple questions (one at a time), then saves your answers to `.infra/config.yml` in your project. This file becomes the source of truth for everything that follows.

**When it fires:** After assessing, or when you want to choose or change your hosting setup — "set up hosting", "change my setup", "I want to use Railway".

**Never:** writes a secret value into the config file — only the *names* of the secrets you'll need. Never overwrites your existing config without showing you what changes first.
</details>

<details>
<summary><strong>Secrets</strong> — your keys, handled safely</summary>

**What it does:** Collects the keys and passwords your app needs and sets them securely on the platform. Also scans your project for secrets accidentally left in your code and helps you remove them before they reach git.

**When it fires:** Before any deploy, or when you mention API keys, passwords, tokens, `.env` files, or "it works locally but not deployed".

**Never:** writes your secret values to disk or into git. Values are typed once (hidden) and sent straight to the platform.
</details>

<details>
<summary><strong>Provision</strong> — build the infrastructure 🔒</summary>

**What it does:** Creates all the cloud infrastructure your app needs — hosting, database, and (if needed) a speed layer — according to your config. Shows you the monthly cost before it creates anything.

**When it fires:** Only when you *explicitly* ask — "set up the infrastructure", "create the server and database". It will **not** fire on a passing mention like "I'll need a database eventually."

**Never:** creates anything without showing the cost and getting your "yes" first. Never creates duplicate resources if you run it twice — it checks what already exists.
</details>

<details>
<summary><strong>Deploy</strong> — ship it 🔒</summary>

**What it does:** Builds your app, deploys it to your testing environment, health-checks it, and — after your confirmation — promotes it to your live site. Auto-rolls-back if a deploy fails its health check. Keeps the previous version pinned so "rollback" reverts in one step.

**When it fires:** Only when you *explicitly* ask — "deploy", "ship it", "go live", "push to production". It will **not** fire on "I'm thinking about deploying soon."

**Never:** deploys to your live site without a second confirmation (you type `DEPLOY`). Never deploys if a leaked secret is detected in your staged files.
</details>

<details>
<summary><strong>Database</strong> — change your data structure safely</summary>

**What it does:** Runs database migrations (adding tables, columns, etc.) safely — testing environment first, with a backup reminder, and a hard stop on destructive changes to your live data unless you explicitly confirm.

**When it fires:** When you mention migrations, schema changes, adding/removing tables or columns, or "update the database".

**Never:** runs a destructive change (dropping a table or column) on your live database without an explicit typed confirmation on top of the normal live-site lock. Never constructs a `DROP` itself — it only detects them in *your* migration files and gates on them.
</details>

<details>
<summary><strong>Domain</strong> — your own web address</summary>

**What it does:** Walks you through pointing your custom domain (like `myapp.com`) at your app, gives you the exact DNS records to paste at your registrar, then verifies it resolved and that the secure `https://` connection is active.

**When it fires:** When you mention your domain name, custom URL, DNS, HTTPS, or "I want to use my own domain".

**Never:** invents a DNS record value — it only relays what the platform actually shows you. Never claims the secure connection is active without checking.
</details>

<details>
<summary><strong>Doctor</strong> — fix a broken deployment</summary>

**What it does:** When your live app misbehaves, runs a fixed diagnostic checklist in order — app version, dependencies, secrets, database connectivity, ports/health, recent logs — reports findings in plain English, and proposes the single most likely fix. Applies it only after you confirm.

**When it fires:** When you say the app is down, broken, erroring, won't start, shows a blank page, or "works locally but not in production".

**Never:** applies a fix without your confirmation. Never runs destructive commands as part of diagnosing.
</details>

<details>
<summary><strong>Teardown</strong> — delete everything, stop billing 🔒</summary>

**What it does:** Permanently deletes your project's hosting, database, and all data to stop all charges. This is the most destructive thing Vibeops can do — there's no undo.

**When it fires:** *Only* when you explicitly ask to tear down, delete, remove, or stop paying for your app. "I don't need this anymore" alone is not enough — it'll confirm you really mean delete-everything.

**Never:** runs from a vague mention. Requires two separate typed confirmations (your app name, then `DELETE EVERYTHING`) and then confirms you completed the final dashboard step before claiming success.
</details>

> 🔒 = these three skills (**provision**, **deploy**, **teardown**) only ever run when you explicitly ask. They never trigger from an offhand or future-tense mention, because they cost money or can't be undone.

---

## How it keeps you safe

Vibeops follows six hard rules on every action that touches the real world. They're the whole reason it's safe to hand it the keys.

| # | Rule | What it means for you |
|---|---|---|
| 1 | **Destructive-command blocklist** | Commands that wipe data or force-overwrite (`rm -rf`, dropping a database, force-pushing to your main branch) are refused outright — it explains what it blocked and offers a safe alternative instead. |
| 2 | **Live-site lock** | Anything touching your live site shows you a plain-language diff of what changes, then waits for you to type **`DEPLOY`**. No accidental production changes. |
| 3 | **Leak gate** | Before any deploy or commit, it scans for keys, passwords, and stray `.env` files. If it finds one, it **stops** and helps you remove it — secrets in git are compromised the moment they land. |
| 4 | **Cost interstitial** | Anything billable prints an estimate first — `"This will cost approximately $X/month"` — and waits for your "yes". No surprise bills. |
| 5 | **Dry-run first** | Provision, deploy, and migrate always print a numbered plan of exactly what they'll do before doing any of it. You confirm the plan, then it runs. |
| 6 | **Idempotency** | Running anything twice is safe. It checks what already exists and skips it — re-running provision never creates a second database or doubles your bill. |

The confirmation words you'll actually type are short and deliberate: **`yes`** for a plan, **`DEPLOY`** for your live site, and for teardown — your app's name, then **`DELETE EVERYTHING`**. They're hard to type by accident, which is the point.

---

## What it costs

Vibeops itself is free and open source. You only pay your hosting platform. On Railway (the default), real-world costs by app shape:

| Your app | Roughly |
|---|---|
| Static site (no backend) | **$0–5/month** |
| App with no database | **$5–10/month** |
| App **+ a database** | **$15–25/month** |
| App + database **+ speed layer** | **$30–40/month** |
| Full stack (everything) | **$35–45/month** |

**The honest reality on Railway (2026):** there's no permanent free tier. New accounts get **$5 in trial credit**, then it's the Hobby plan ($5/month base) or Pro ($20/month base), plus usage. Estimates above include usage for a small launch and will vary as your traffic grows.

**You will never be charged by surprise.** Every billable step shows the price first and waits (see Rule 4 above). If a number looks too high, say "cancel" and nothing runs.

---

## Where your settings live

When you configure your app, Vibeops writes one small file to your project: **`.infra/config.yml`**. This is your setup — the single source of truth every step reads from. It's plain, readable, and **safe to commit to git.**

A typical one looks like this:

```yaml
# .infra/config.yml — Generated by vibeops-configure. Edit with care.
profile: launch
app:
  name: task-tracker
  type: fullstack
stack:
  framework: next
  runtime: node-20
  build: npm run build
  start: npm start
host: railway
database:
  engine: postgres
  managed: true
  backups: daily
domain: ""              # empty = free Railway address for now
environments: [dev, prod]
secrets:                # NAMES ONLY — the actual values live on the platform, never here
  - DATABASE_URL
  - NEXTAUTH_SECRET
```

The one thing to know: the `secrets:` list contains only the **names** of your secrets. Your actual keys and passwords are never written here — they're set on the hosting platform and never touch your repo. That's by design.

You can edit this file by hand if you know what you're doing, or just tell Vibeops "change my setup" and it'll update it for you.

---

## Platforms

**Railway** *(default, fully supported)* — Simple, developer-friendly, predictable. Managed databases, automatic backups, one-click rollback, and a clean deploy flow. It's the recommended choice and what every walkthrough here uses.

**Render** *(coming soon)* — Supported as an alternative in a basic form. Full Render support is on the roadmap; for now, Railway is the path that works end-to-end.

---

## Troubleshooting

<details>
<summary>Common questions — click to expand</summary>

<br>

**Nothing happened when I said "deploy."**
Vibeops needs your project configured first. Say "set up hosting" to run the configure step — it'll create your `.infra/config.yml`. The deploy step also only fires on an explicit ask ("deploy", "ship it"), by design.

**It's asking me to type `DEPLOY` in capitals.**
That's the live-site lock (Rule 2). It's intentional — typing `DEPLOY` is your confirmation that you really want to update your live site. Type it exactly, in capitals, to proceed, or anything else to cancel.

**It stopped and said it found a secret.**
That's the leak gate (Rule 3) doing its job — it caught a key or password that was about to end up in git. Let it walk you through removing it (it's usually adding the file to `.gitignore` and untracking it). This protects you; don't skip it.

**Where's my live URL?**
After a successful deploy, Vibeops prints it. You can also ask "what's my live URL?" anytime, or check your Railway dashboard.

**My site broke after a deploy.**
Say **"rollback"** — it reverts to the previous version in one step. Then say **"doctor"** to find out what went wrong.

**I'm worried about the bill.**
Nothing billable runs without showing you the cost and waiting for your "yes." To stop all charges entirely, say "tear this down" — it deletes everything (after heavy confirmation) so billing stops.

</details>

---

## FAQ

<details>
<summary>Is it safe? Will it delete my stuff? Does it work with Cursor? — click to expand</summary>

<br>

**Is it safe to let it run things on my account?**
Yes — that's the entire design. It refuses destructive commands, locks your live site behind a typed confirmation, scans for leaked secrets before every deploy, shows costs before spending, and never deletes anything without two explicit confirmations. See [How it keeps you safe](#how-it-keeps-you-safe).

**Will it delete my stuff?**
Only if you explicitly ask it to, via the teardown skill, and only after you type your app name *and* `DELETE EVERYTHING`. It will never delete anything on its own.

**Does it work with Cursor or Codex?**
**Codex: yes.** Vibeops ships a first-class OpenAI Codex adapter — the same 9 skills plus router, reusing the exact same shared scripts and reference docs as the Claude Code plugin. See [`codex/README.md`](codex/README.md) to install and use it in Codex. **Cursor** is still planned (see the [Roadmap](#roadmap)). **Claude Code** remains fully supported as before.

**What if I already have a Railway project?**
The provision step checks what already exists and links to it rather than creating duplicates (Rule 6). It won't double up your resources or your bill.

**Can I see the actual config / YAML?**
Yes — just ask. By default it talks in plain English, but say "show me the config" and it'll show you the raw `.infra/config.yml`.

**What's not built yet?**
Only the `launch` profile is fully built today. Two other profiles (a throwaway `demo` setup and a `vps` self-hosted setup) and fuller Render support are planned — see the [Roadmap](#roadmap).

</details>

---

## Roadmap

- ✅ **`launch` profile** — full path from code to a live, monitored, custom-domain deployment on Railway. **Done.**
- ⏳ **`demo` profile** — a quick, cheap, throwaway setup for showing something off.
- ⏳ **`vps` profile** — a self-hosted option for people who want to run on their own server.
- ⏳ **Fuller Render support** — bring Render to parity with Railway.
- ✅ **Codex adapter** — Vibeops runs in OpenAI Codex too, as skills that reuse the same shared scripts and references. See [`codex/README.md`](codex/README.md). **Done.**
- ⏳ **Cursor adapter** — reuse the same portable scripts via `.cursor/rules/` so Vibeops works in Cursor too.

---

## Contributing

Vibeops is a Claude Code plugin: plain `SKILL.md` files, markdown slash commands, and bash scripts — no build step, no framework. If you can read Markdown and shell, you can contribute.

<details>
<summary>Repo layout & house rules — click to expand</summary>

<br>

**Repo layout:**

```
vibeops/
├── .claude-plugin/
│   ├── plugin.json       # plugin manifest (name, version, metadata)
│   └── marketplace.json  # one-repo marketplace for /plugin install
├── skills/
│   ├── vibeops/          # the router — routes intent to the right sub-skill
│   └── …                 # the nine sub-skills, one folder each
├── commands/             # the /vibeops-* slash commands (thin wrappers over skills)
├── references/           # shared specs loaded on demand
│   ├── safety-rules.md   # the six guardrails — encoded once, referenced everywhere
│   ├── config-schema.md  # the .infra/config.yml schema
│   ├── railway.md        # Railway recipe (loaded when host: railway)
│   └── render.md         # Render recipe
├── scripts/              # deterministic bash for anything risky
└── evals/evals.json      # trigger test cases (which prompt should fire which skill)
```

Scripts are invoked from skills via `${CLAUDE_PLUGIN_ROOT}/scripts/…` so they resolve correctly after the plugin is copied into Claude Code's cache on install. Slash commands stay thin — they defer to the matching skill, keeping one source of truth in `skills/` (and keeping the logic portable for the planned Cursor/Codex adapters).

**House rules** (from the build playbook — please keep them):

1. **Zero jargon by default.** Never expose "Postgres", "Redis", "env var" to the user unless they used the word first. Translate.
2. **Plan before action.** Every side-effecting step prints a plain plan and waits for "yes."
3. **Idempotent.** Re-running never double-provisions or double-charges.
4. **State in the config file**, not the model's memory.
5. **Deterministic scripts** for anything risky (deploy, migrate, secrets, rollback) — never freehand CLI.
6. **Secret names only.** No secret values in the repo, in the config, or in model output — ever.

The trigger test cases in `evals/evals.json` map realistic user prompts to the skill that should handle them (including cases that should *not* trigger the gated skills). Add a case when you change routing.

</details>

---

## License

MIT — see [LICENSE](LICENSE).

<div align="center">
<sub>Built for people who'd rather ship than configure. 🚀</sub>
</div>
