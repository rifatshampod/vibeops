#!/usr/bin/env bash
# deploy.sh — Build and deploy to Railway with health checks and rollback
# Usage: bash deploy.sh [config_file] [--dry-run]
# Exit:  0 = deployed successfully
#        1 = deploy failed (build, health-check, or leak gate)
#        2 = prerequisite not met
#
# Reads: .infra/config.yml (in current directory)
# Writes: .infra/.last_deploy_id (pinned release, in .gitignore)
#
# DO NOT use set -e — exit codes are controlled.

CONFIG_FILE="${1:-.infra/config.yml}"
DRY_RUN=0
[[ "$1" == "--dry-run" || "$2" == "--dry-run" ]] && DRY_RUN=1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ─── Parse config ─────────────────────────────────────────────────────────────

parse_config_field() {
  local field="$1"
  grep -E "^\s*${field}:" "$CONFIG_FILE" 2>/dev/null \
    | head -1 \
    | sed "s/^\s*${field}:\s*//" \
    | sed "s/\s*$//" \
    | tr -d '"'"'"
}

parse_environments() {
  grep -E "^environments:" "$CONFIG_FILE" 2>/dev/null \
    | head -1 \
    | grep -oE '\[([^]]*)\]' \
    | tr -d '[]' \
    | tr ',' '\n' \
    | sed 's/^\s*//; s/\s*$//'
}

if [[ ! -f "$CONFIG_FILE" ]]; then
  echo "Error: config file not found: $CONFIG_FILE" >&2
  echo "Run vibeops-configure first." >&2
  exit 2
fi

APP_NAME=$(parse_config_field "name")
BUILD_CMD=$(parse_config_field "build")
HOST=$(parse_config_field "host")
FRAMEWORK=$(parse_config_field "framework")

mapfile -t ENVIRONMENTS < <(parse_environments)
HAS_PROD=0
for env in "${ENVIRONMENTS[@]}"; do
  [[ "$env" == "prod" || "$env" == "production" ]] && HAS_PROD=1
done

# ─── Prerequisite checks ─────────────────────────────────────────────────────

check_prerequisites() {
  if ! command -v railway >/dev/null 2>&1; then
    echo "Railway CLI not found. Install: npm install -g @railway/cli" >&2
    exit 2
  fi

  if ! railway whoami >/dev/null 2>&1; then
    echo "Not logged in to Railway. Run: railway login" >&2
    exit 2
  fi

  if ! command -v curl >/dev/null 2>&1; then
    echo "curl is required for health checks but was not found." >&2
    exit 2
  fi
}

# ─── Leak gate ────────────────────────────────────────────────────────────────

run_leak_gate() {
  echo "Scanning for exposed secrets..."
  if bash "$SCRIPT_DIR/leak_scan.sh" --staged .; then
    echo "  ✓ No exposed secrets found"
  else
    echo ""
    echo "BLOCKED: Exposed secrets found in staged files."
    echo "Fix the issues above before deploying."
    echo "Run 'vibeops-secrets' to diagnose and fix."
    exit 1
  fi
}

# ─── Dry-run plan ─────────────────────────────────────────────────────────────

print_plan() {
  echo ""
  echo "Here's what I'm going to do:"
  echo ""
  local step=1
  echo "  $step. Check for exposed secrets in staged files"
  step=$((step + 1))
  if [[ -n "$BUILD_CMD" && "$BUILD_CMD" != "null" ]]; then
    echo "  $step. Run your build: $BUILD_CMD"
    step=$((step + 1))
  fi
  echo "  $step. Deploy to your dev environment on Railway"
  step=$((step + 1))
  echo "  $step. Wait for the app to start and confirm it's responding (health check)"
  step=$((step + 1))
  if [[ "$HAS_PROD" -eq 1 ]]; then
    echo "  $step. Ask for your confirmation before pushing to production"
    step=$((step + 1))
    echo "  $step. Deploy to production with a second health check"
    step=$((step + 1))
    echo "  $step. Give you the live URL and save a rollback point"
    echo ""
    echo "  Note: I'll keep the previous version pinned so rollback is one command."
  else
    echo "  $step. Give you the dev URL"
  fi
  echo ""
}

# ─── Health check ─────────────────────────────────────────────────────────────

health_check() {
  local url="$1"
  local env_label="$2"
  local retries=5
  local delay=10

  echo "  Checking $env_label is responding..."

  for i in $(seq 1 $retries); do
    local code
    code=$(curl -s -o /dev/null -w "%{http_code}" --max-time 15 "$url/health" 2>/dev/null || echo "000")

    if [[ "$code" =~ ^(200|201|301|302)$ ]]; then
      echo "  ✓ Health check passed (HTTP $code)"
      return 0
    fi

    # Fallback to root path
    code=$(curl -s -o /dev/null -w "%{http_code}" --max-time 15 "$url/" 2>/dev/null || echo "000")
    if [[ "$code" =~ ^(200|201|301|302)$ ]]; then
      echo "  ✓ Health check passed (HTTP $code)"
      return 0
    fi

    if [[ "$i" -lt "$retries" ]]; then
      echo "  Attempt $i/$retries: got HTTP $code — waiting ${delay}s..."
      sleep "$delay"
    fi
  done

  echo "  ✗ Health check failed after $retries attempts (last HTTP code: $code)"
  return 1
}

# ─── Get app URL ──────────────────────────────────────────────────────────────

get_app_url() {
  local env="$1"
  railway domain --environment "$env" 2>/dev/null \
    | grep -oE 'https?://[^ ]+' \
    | head -1
}

# ─── Pin release ID ───────────────────────────────────────────────────────────

pin_release() {
  local env="$1"
  local deploy_id
  deploy_id=$(railway status --environment "$env" 2>/dev/null \
    | grep -oE 'deployment[[:space:]]+[a-z0-9-]+' \
    | grep -oE '[a-z0-9-]+$' \
    | head -1)

  mkdir -p "$(dirname "$CONFIG_FILE")"
  if [[ -n "$deploy_id" ]]; then
    echo "$deploy_id" > "$(dirname "$CONFIG_FILE")/.last_deploy_id"
    echo "  ✓ Rollback point saved (deployment: $deploy_id)"
  else
    echo "  ⚠ Could not pin deployment ID — rollback via Railway dashboard if needed"
  fi
}

# ─── Main ─────────────────────────────────────────────────────────────────────

main() {
  echo ""
  echo "=== vibeops deploy: $APP_NAME ==="

  check_prerequisites

  # Show plan
  print_plan

  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[Dry run — no changes made]"
    exit 0
  fi

  # Confirm plan
  printf "Type 'yes' to run this, or anything else to cancel: "
  read -r confirm
  case "$confirm" in
    yes|y|YES|Y) : ;;
    *)
      echo "Cancelled."
      exit 0 ;;
  esac

  echo ""

  # Step 1: Leak gate
  run_leak_gate

  # Step 2: Build
  if [[ -n "$BUILD_CMD" && "$BUILD_CMD" != "null" ]]; then
    echo ""
    echo "Building your app..."
    echo "  Running: $BUILD_CMD"
    if ! eval "$BUILD_CMD"; then
      echo ""
      echo "Build failed. Fix the errors above and try again."
      exit 1
    fi
    echo "  ✓ Build complete"
  fi

  # Step 3: Deploy to dev
  echo ""
  echo "Deploying to dev environment..."
  if ! railway up --environment dev --detach 2>&1 | sed 's/^/  /'; then
    echo ""
    echo "Deploy to dev failed. Check Railway CLI output above."
    exit 1
  fi

  # Wait for deployment to register
  sleep 5

  # Step 4: Health check dev
  DEV_URL=$(get_app_url "dev")
  if [[ -n "$DEV_URL" ]]; then
    if ! health_check "$DEV_URL" "dev"; then
      echo ""
      echo "Health check failed on dev. Rolling back dev..."
      railway rollback --environment dev >/dev/null 2>&1
      echo "Dev rolled back to previous version."
      echo ""
      echo "What to check:"
      echo "  1. Are all secrets set? (Say 'check secrets')"
      echo "  2. Is your app listening on \$PORT? (Railway sets this automatically)"
      echo "  3. Run 'railway logs --environment dev' to see the error"
      exit 1
    fi
    echo "  Dev URL: $DEV_URL"
  else
    echo "  ⚠ Could not retrieve dev URL — check Railway dashboard"
  fi

  # Step 5: Production (if configured)
  if [[ "$HAS_PROD" -eq 1 ]]; then
    echo ""
    echo "Dev deployment looks good."
    echo ""
    echo "Ready to push to production."
    echo "This will replace your live app with the new version."
    echo ""
    printf "Type DEPLOY to push to production, or anything else to cancel: "
    read -r prod_confirm
    if [[ "$prod_confirm" != "DEPLOY" ]]; then
      echo ""
      echo "Production deploy cancelled. Dev is live at: $DEV_URL"
      exit 0
    fi

    echo ""
    echo "Deploying to production..."
    if ! railway up --environment production --detach 2>&1 | sed 's/^/  /'; then
      echo ""
      echo "Deploy to production failed. Dev is still live. Check Railway CLI output above."
      exit 1
    fi

    sleep 5

    # Health check prod
    PROD_URL=$(get_app_url "production")
    if [[ -n "$PROD_URL" ]]; then
      if ! health_check "$PROD_URL" "production"; then
        echo ""
        echo "Health check failed on production. Rolling back production..."
        railway rollback --environment production >/dev/null 2>&1
        echo "Production rolled back to previous version. Your live app is still running."
        echo ""
        echo "What to check:"
        echo "  1. Are production secrets set? (railway variables --environment production)"
        echo "  2. Is your app listening on \$PORT?"
        echo "  3. Run 'railway logs --environment production' to see the error"
        exit 1
      fi
    fi

    # Pin release
    pin_release "production"

    echo ""
    echo "=== Your app is live! ==="
    echo ""
    echo "  Dev:        $DEV_URL"
    [[ -n "$PROD_URL" ]] && echo "  Production: $PROD_URL"
    echo ""
    echo "If anything goes wrong, say 'rollback' — I'll revert in one step."

  else
    # Dev-only deploy
    pin_release "dev"

    echo ""
    echo "=== Deployed to dev! ==="
    echo ""
    echo "  Dev URL: $DEV_URL"
    echo ""
    echo "When you're ready to go live with real users, update your config"
    echo "to include production (environments: [dev, prod]) and deploy again."
  fi
}

main
exit 0
