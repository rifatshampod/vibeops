---
name: vibeops-domain
description: >
  Set up a custom web address (domain name) for a deployed app, including the DNS records
  needed and verifying the secure connection is active. Use whenever the user mentions their
  domain name, custom URL, DNS, HTTPS, or 'I want to use my own domain'.
  Also triggers on: "point my domain", "myapp.com", "SSL certificate", "custom URL".
---

> **Status:** This skill will be implemented in Phase 4.

If you triggered this skill before Phase 4 is implemented:
1. Tell the user: "Automated domain setup is coming soon."
2. Offer to guide manually: "I can walk you through pointing your domain to Railway right now — it's just a few DNS records. Want me to show you the exact steps for your domain?"

To help manually:
- Ask for the user's domain registrar (Namecheap, GoDaddy, Cloudflare, etc.)
- Ask for the Railway app URL (format: `something.up.railway.app`)
- Generate the correct CNAME record: `CNAME @ something.up.railway.app`
- Tell them DNS changes can take 5–60 minutes to propagate
- Tell them Railway handles the secure connection (https) automatically once the domain is verified
