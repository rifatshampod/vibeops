#!/usr/bin/env bash
# rollback.sh — One-command rollback to the previous pinned Railway deployment
# Usage: bash rollback.sh [dev|prod] [config_file]
# Exit:  0 = rollback successful
#        1 = rollback failed or cancelled
#        2 = prerequisite not met
#
# Requires: Railway CLI authenticated, .infra/.last_deploy_id written by deploy.sh

ENV_ARG="${1:-}"
CONFIG_FILE="${2:-.infra/config.yml}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAST_DEPLOY_FILE="$(dirname "$CONFIG_FILE")/.last_deploy_id"

# ─── Environment selection ────────────────────────────────────────────────────

select_environment() {
  case "$ENV_ARG" in
    dev|development)   echo "dev" ;;
    prod|production)   echo "production" ;;
    "")
      echo ""
      echo "Which environment do you want to roll back?"
      echo "  1) dev"
      echo "  2) production"
      printf "Choose [1/2]: "
      read -r choice
      case "$choice" in
        1|dev)        echo "dev" ;;
        2|prod|production) echo "production" ;;
        *)
          echo "Invalid choice." >&2
          exit 2 ;;
      esac ;;
    *)
      echo "Error: environment must be 'dev' or 'prod', got: $ENV_ARG" >&2
      exit 2 ;;
  esac
}

TARGET_ENV=$(select_environment)

# ─── Prerequisite checks ─────────────────────────────────────────────────────

if ! command -v railway >/dev/null 2>&1; then
  echo "Railway CLI not found. Install: npm install -g @railway/cli" >&2
  exit 2
fi

if ! railway whoami >/dev/null 2>&1; then
  echo "Not logged in to Railway. Run: railway login" >&2
  exit 2
fi

# ─── Check for pinned deploy ID ───────────────────────────────────────────────

LAST_DEPLOY_ID=""
if [[ -f "$LAST_DEPLOY_FILE" ]]; then
  LAST_DEPLOY_ID=$(cat "$LAST_DEPLOY_FILE" 2>/dev/null | tr -d '[:space:]')
fi

echo ""
if [[ -n "$LAST_DEPLOY_ID" ]]; then
  echo "Rolling back $TARGET_ENV to previous deployment (ID: $LAST_DEPLOY_ID)."
else
  echo "No pinned deployment ID found (.infra/.last_deploy_id missing)."
  echo "Railway will roll back to the most recent previous deployment."
fi

echo "This will replace the currently running version of your app."
echo ""
printf "Type ROLLBACK to continue, or anything else to cancel: "
read -r confirm

if [[ "$confirm" != "ROLLBACK" ]]; then
  echo "Cancelled. No changes made."
  exit 0
fi

# ─── Execute rollback ─────────────────────────────────────────────────────────

echo ""
echo "Rolling back $TARGET_ENV..."

if ! railway rollback --environment "$TARGET_ENV" 2>&1 | sed 's/^/  /'; then
  echo ""
  echo "Rollback command failed. Try manually:"
  echo "  Railway Dashboard → your project → your app service → Deployments → Rollback"
  exit 1
fi

sleep 5

# ─── Health check after rollback ─────────────────────────────────────────────

health_check_post_rollback() {
  local env="$1"
  local retries=5
  local delay=10

  local url
  url=$(railway domain --environment "$env" 2>/dev/null | grep -oE 'https?://[^ ]+' | head -1)

  if [[ -z "$url" ]]; then
    echo "  ⚠ Could not retrieve URL — verify rollback in Railway dashboard"
    return
  fi

  echo "  Checking the rolled-back version is responding..."

  for i in $(seq 1 $retries); do
    local code
    code=$(curl -s -o /dev/null -w "%{http_code}" --max-time 15 "$url/health" 2>/dev/null || echo "000")
    [[ "$code" =~ ^(200|201|301|302)$ ]] && { echo "  ✓ App is responding (HTTP $code)"; echo "  URL: $url"; return 0; }

    code=$(curl -s -o /dev/null -w "%{http_code}" --max-time 15 "$url/" 2>/dev/null || echo "000")
    [[ "$code" =~ ^(200|201|301|302)$ ]] && { echo "  ✓ App is responding (HTTP $code)"; echo "  URL: $url"; return 0; }

    [[ "$i" -lt "$retries" ]] && { echo "  Attempt $i/$retries: HTTP $code — waiting ${delay}s..."; sleep "$delay"; }
  done

  echo "  ✗ Rolled-back version is not responding (HTTP $code)"
  echo "  Check Railway dashboard: the previous deployment may also have issues."
  return 1
}

health_check_post_rollback "$TARGET_ENV"

# Clear the pinned deploy ID since we've now moved back
if [[ -f "$LAST_DEPLOY_FILE" ]]; then
  rm -f "$LAST_DEPLOY_FILE" 2>/dev/null
  echo ""
  echo "Rollback point cleared. Next deploy will set a new one."
fi

echo ""
echo "Rollback complete."
exit 0
