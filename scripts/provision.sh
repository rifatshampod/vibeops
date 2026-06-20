#!/usr/bin/env bash
# provision.sh — Idempotent Railway project + managed resource creation
# Usage: bash provision.sh [config_file]
# Exit:  0 = provisioned (or already up to date)
#        1 = provision failed or cancelled
#        2 = prerequisite not met
#
# Never duplicates a resource — checks existence before every create call.
#
# DO NOT use set -e — exit codes are intentional and controlled.

CONFIG_FILE="${1:-.infra/config.yml}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ ! -f "$CONFIG_FILE" ]]; then
  echo "Error: config file not found: $CONFIG_FILE" >&2
  echo "Run vibeops-configure first." >&2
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

parse_environments() {
  grep -E "^environments:" "$CONFIG_FILE" 2>/dev/null \
    | head -1 \
    | grep -oE '\[([^]]*)\]' \
    | tr -d '[]' \
    | tr ',' '\n' \
    | sed 's/^\s*//; s/\s*$//'
}

APP_NAME=$(parse_config_field "name")
DB_BACKUPS=$(parse_config_field "backups")

HAS_DATABASE=0
grep -qE "^database:" "$CONFIG_FILE" 2>/dev/null && HAS_DATABASE=1

HAS_CACHE=0
grep -qE "^cache:" "$CONFIG_FILE" 2>/dev/null && HAS_CACHE=1

mapfile -t ENVIRONMENTS < <(parse_environments)
HAS_PROD=0
for env in "${ENVIRONMENTS[@]}"; do
  [[ "$env" == "prod" || "$env" == "production" ]] && HAS_PROD=1
done

# ─── Prerequisite checks ─────────────────────────────────────────────────────

if ! command -v railway >/dev/null 2>&1; then
  echo "Railway CLI not found. Install: npm install -g @railway/cli" >&2
  exit 2
fi

if ! railway whoami >/dev/null 2>&1; then
  echo "Not logged in to Railway. Run: railway login" >&2
  exit 2
fi

# ─── Existence checks (idempotency) ──────────────────────────────────────────

PROJECT_LINKED=0
STATUS_OUTPUT=""
STATUS_OUTPUT=$(railway status 2>/dev/null)
if [[ -n "$STATUS_OUTPUT" ]] && ! echo "$STATUS_OUTPUT" | grep -qiE "no project linked|not linked|no linked project"; then
  echo "$STATUS_OUTPUT" | grep -qiE "project" && PROJECT_LINKED=1
fi

environment_exists() {
  local env_name="$1"
  railway status 2>/dev/null | grep -qiE "(^|[^a-z])${env_name}([^a-z]|$)"
}

service_exists() {
  local pattern="$1"
  railway status 2>/dev/null | grep -qiE "$pattern"
}

DEV_EXISTS=0
[[ "$PROJECT_LINKED" -eq 1 ]] && environment_exists "dev" && DEV_EXISTS=1

PROD_EXISTS=0
[[ "$PROJECT_LINKED" -eq 1 ]] && environment_exists "production" && PROD_EXISTS=1

POSTGRES_EXISTS=0
[[ "$PROJECT_LINKED" -eq 1 ]] && service_exists "postgres" && POSTGRES_EXISTS=1

REDIS_EXISTS=0
[[ "$PROJECT_LINKED" -eq 1 ]] && service_exists "redis" && REDIS_EXISTS=1

# ─── Cost interstitial (Rule 4) ──────────────────────────────────────────────

print_cost_estimate() {
  local low=5
  local high=10
  [[ "$HAS_DATABASE" -eq 1 && "$POSTGRES_EXISTS" -eq 0 ]] && { low=$((low + 5)); high=$((high + 10)); }
  [[ "$HAS_CACHE" -eq 1 && "$REDIS_EXISTS" -eq 0 ]] && { low=$((low + 5)); high=$((high + 10)); }

  echo ""
  echo "This will cost approximately \$${low}-${high}/month."
  echo "Breakdown:"
  echo "  - Compute (your app running): \$5-10/month"
  [[ "$HAS_DATABASE" -eq 1 && "$POSTGRES_EXISTS" -eq 0 ]] && echo "  - Database: +\$5-10/month"
  [[ "$HAS_CACHE" -eq 1 && "$REDIS_EXISTS" -eq 0 ]] && echo "  - Caching layer: +\$5-10/month"
  echo ""
}

# ─── Dry-run plan (Rule 5) ────────────────────────────────────────────────────

print_plan() {
  echo "Here's what I'm going to do:"
  echo ""
  local step=1

  if [[ "$PROJECT_LINKED" -eq 1 ]]; then
    echo "  $step. Use your existing Railway project ($APP_NAME)"
  else
    echo "  $step. Create a new Railway project: $APP_NAME"
  fi
  step=$((step + 1))

  if [[ "$DEV_EXISTS" -eq 1 ]]; then
    echo "  $step. Dev environment already exists — skip"
  else
    echo "  $step. Create a dev environment"
  fi
  step=$((step + 1))

  if [[ "$HAS_PROD" -eq 1 ]]; then
    if [[ "$PROD_EXISTS" -eq 1 ]]; then
      echo "  $step. Production environment already exists — skip"
    else
      echo "  $step. Create a production environment"
    fi
    step=$((step + 1))
  fi

  if [[ "$HAS_DATABASE" -eq 1 ]]; then
    if [[ "$POSTGRES_EXISTS" -eq 1 ]]; then
      echo "  $step. Database already set up — skip"
    else
      echo "  $step. Add a managed database (backed up $DB_BACKUPS)"
    fi
    step=$((step + 1))
  fi

  if [[ "$HAS_CACHE" -eq 1 ]]; then
    if [[ "$REDIS_EXISTS" -eq 1 ]]; then
      echo "  $step. Caching layer already set up — skip"
    else
      echo "  $step. Add a caching layer"
    fi
    step=$((step + 1))
  fi

  echo ""
}

# ─── Main ─────────────────────────────────────────────────────────────────────

echo ""
echo "=== vibeops provision: $APP_NAME ==="

print_cost_estimate
print_plan

printf "Type 'yes' to run this, or anything else to cancel: "
read -r confirm
case "$confirm" in
  yes|y|YES|Y) : ;;
  *) echo "Cancelled."; exit 0 ;;
esac

echo ""
CREATED=()
SKIPPED=()
FAILED=()

# Project
if [[ "$PROJECT_LINKED" -eq 1 ]]; then
  SKIPPED+=("Project (already linked)")
else
  echo "Creating Railway project..."
  if railway init --name "$APP_NAME" 2>&1 | sed 's/^/  /'; then
    CREATED+=("Project")
  else
    FAILED+=("Project")
    echo ""
    echo "Could not create the project. Try 'railway init' manually, or 'railway link' if one already exists."
    exit 1
  fi
fi

# Dev environment
if [[ "$DEV_EXISTS" -eq 1 ]]; then
  SKIPPED+=("Dev environment (already exists)")
else
  echo "Creating dev environment..."
  if railway environment create dev 2>&1 | sed 's/^/  /'; then
    CREATED+=("Dev environment")
  else
    FAILED+=("Dev environment")
  fi
fi

# Production environment
if [[ "$HAS_PROD" -eq 1 ]]; then
  if [[ "$PROD_EXISTS" -eq 1 ]]; then
    SKIPPED+=("Production environment (already exists)")
  else
    echo "Creating production environment..."
    if railway environment create production 2>&1 | sed 's/^/  /'; then
      CREATED+=("Production environment")
    else
      FAILED+=("Production environment")
    fi
  fi
fi

# Database
if [[ "$HAS_DATABASE" -eq 1 ]]; then
  if [[ "$POSTGRES_EXISTS" -eq 1 ]]; then
    SKIPPED+=("Database (already exists)")
  else
    echo "Adding a managed database..."
    if railway add --plugin postgresql 2>&1 | sed 's/^/  /'; then
      CREATED+=("Database")
    else
      FAILED+=("Database")
    fi
  fi
fi

# Cache
if [[ "$HAS_CACHE" -eq 1 ]]; then
  if [[ "$REDIS_EXISTS" -eq 1 ]]; then
    SKIPPED+=("Caching layer (already exists)")
  else
    echo "Adding a caching layer..."
    if railway add --plugin redis 2>&1 | sed 's/^/  /'; then
      CREATED+=("Caching layer")
    else
      FAILED+=("Caching layer")
    fi
  fi
fi

echo ""
echo "=== Done ==="
[[ ${#CREATED[@]} -gt 0 ]] && { echo "Created:"; for c in "${CREATED[@]}"; do echo "  ✓ $c"; done; }
[[ ${#SKIPPED[@]} -gt 0 ]] && { echo "Already set up:"; for s in "${SKIPPED[@]}"; do echo "  - $s"; done; }
[[ ${#FAILED[@]} -gt 0 ]] && { echo "Failed:"; for f in "${FAILED[@]}"; do echo "  ✗ $f"; done; }

if [[ "$HAS_DATABASE" -eq 1 || "$HAS_CACHE" -eq 1 ]]; then
  echo ""
  echo "Note: connection details for your database/cache are set automatically — no manual secret needed for those."
fi

if [[ ${#FAILED[@]} -gt 0 ]]; then
  exit 1
fi

exit 0
