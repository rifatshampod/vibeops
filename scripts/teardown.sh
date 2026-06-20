#!/usr/bin/env bash
# teardown.sh — Safely tear down provisioned Railway resources to stop billing
# Usage: bash teardown.sh [config_file]
# Exit:  0 = torn down (or user confirmed manual deletion via dashboard)
#        1 = cancelled by user
#        2 = prerequisite not met
#
# The Railway CLI has no documented full-project-delete command — this script
# never fabricates one. It confirms intent twice, then routes to the exact
# Dashboard steps rather than guessing at a destructive flag that may not exist.
#
# DO NOT use set -e — exit codes are intentional and controlled.

CONFIG_FILE="${1:-.infra/config.yml}"

if [[ ! -f "$CONFIG_FILE" ]]; then
  echo "Error: config file not found: $CONFIG_FILE" >&2
  exit 2
fi

# ─── Parse config ─────────────────────────────────────────────────────────────

parse_config_field() {
  local field="$1"
  grep -E "^\s*${field}:" "$CONFIG_FILE" 2>/dev/null \
    | head -1 \
    | sed "s/^\s*${field}:\s*//" \
    | sed "s/\s*$//" \
    | tr -d '"'"'"
}

APP_NAME=$(parse_config_field "name")

if [[ -z "$APP_NAME" || "$APP_NAME" == "null" ]]; then
  echo "Error: could not read app name from $CONFIG_FILE" >&2
  exit 2
fi

# ─── Prerequisite checks ─────────────────────────────────────────────────────

if ! command -v railway >/dev/null 2>&1; then
  echo "Railway CLI not found. Install: npm install -g @railway/cli" >&2
  exit 2
fi

if ! railway whoami >/dev/null 2>&1; then
  echo "Not logged in to Railway. Run: railway login" >&2
  exit 2
fi

# ─── Show what will be deleted ───────────────────────────────────────────────

echo ""
echo "=== vibeops teardown: $APP_NAME ==="
echo ""
echo "This is what's currently set up for this project:"
echo ""
railway status 2>&1 | sed 's/^/  /'
echo ""
echo "Tearing down means permanently deleting this project — its environments,"
echo "database, cache, and all data. This cannot be undone."
echo ""

# ─── Gate 1: type app name ────────────────────────────────────────────────────

printf "Type the app name (%s) to confirm you want to tear this down, or anything else to cancel: " "$APP_NAME"
read -r name_confirm

if [[ "$name_confirm" != "$APP_NAME" ]]; then
  echo ""
  echo "Cancelled. No changes made."
  exit 1
fi

# ─── Gate 2: explicit destructive confirmation ───────────────────────────────

echo ""
printf "Type DELETE EVERYTHING to permanently remove this project and all its data, or anything else to cancel: "
read -r final_confirm

if [[ "$final_confirm" != "DELETE EVERYTHING" ]]; then
  echo ""
  echo "Cancelled. No changes made."
  exit 1
fi

# ─── Execute — no CLI delete command exists, route to Dashboard ─────────────

echo ""
echo "The Railway CLI doesn't have a command to fully delete a project — this has to be done"
echo "from the Railway Dashboard, to make sure you can see exactly what you're removing."
echo ""
echo "Steps:"
echo "  1. Go to https://railway.app/dashboard"
echo "  2. Open the project: $APP_NAME"
echo "  3. Go to Settings -> Danger Zone"
echo "  4. Click 'Delete Project' and confirm"
echo ""
printf "Once you've deleted it in the dashboard, type DONE to finish, or anything else to stop here: "
read -r done_confirm

if [[ "$done_confirm" != "DONE" && "$done_confirm" != "done" ]]; then
  echo ""
  echo "Stopping here. Your project has not been confirmed as deleted."
  exit 1
fi

echo ""
echo "Teardown confirmed. One last thing: check your Railway billing page to make sure"
echo "no further charges show up for this project: https://railway.app/account/billing"
exit 0
