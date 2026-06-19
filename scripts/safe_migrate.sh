#!/usr/bin/env bash
# safe_migrate.sh — Run database migrations safely, with backups and a destructive-change gate
# Usage: bash safe_migrate.sh [dev|prod] [config_file] [--command "custom migrate command"]
# Exit:  0 = migration ran (or nothing to do)
#        1 = migration failed or cancelled by user
#        2 = prerequisite not met
#
# Never runs DROP/TRUNCATE itself — only detects them in the user's migration files and gates on them.
#
# DO NOT use set -e — exit codes are intentional and controlled.

ENV_ARG="${1:-dev}"
CONFIG_FILE="${2:-.infra/config.yml}"
CUSTOM_COMMAND=""
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

for arg in "$@"; do
  case "$arg" in
    --command) NEXT_IS_COMMAND=1 ;;
    *) if [[ "${NEXT_IS_COMMAND:-0}" == "1" ]]; then CUSTOM_COMMAND="$arg"; NEXT_IS_COMMAND=0; fi ;;
  esac
done

case "$ENV_ARG" in
  dev|development)   TARGET_ENV="dev" ;;
  prod|production)   TARGET_ENV="production" ;;
  *)
    echo "Error: environment must be 'dev' or 'prod', got: $ENV_ARG" >&2
    exit 2 ;;
esac

if [[ ! -f "$CONFIG_FILE" ]]; then
  echo "Error: config file not found: $CONFIG_FILE" >&2
  echo "Run vibeops-configure first." >&2
  exit 2
fi

PROJECT_DIR="$(dirname "$CONFIG_FILE")/.."
PROJECT_DIR="$(cd "$PROJECT_DIR" 2>/dev/null && pwd || echo ".")"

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
FRAMEWORK=$(parse_config_field "framework")
DB_ENGINE=$(parse_config_field "engine")
DB_BACKUPS=$(parse_config_field "backups")

HAS_DATABASE=0
grep -qE "^database:" "$CONFIG_FILE" 2>/dev/null && HAS_DATABASE=1

if [[ "$HAS_DATABASE" -eq 0 ]]; then
  echo "Your app doesn't have a database configured. Nothing to migrate."
  exit 0
fi

# ─── Resolve migration command ───────────────────────────────────────────────

resolve_migrate_command() {
  if [[ -n "$CUSTOM_COMMAND" ]]; then
    echo "$CUSTOM_COMMAND"
    return
  fi

  case "$FRAMEWORK" in
    laravel)            echo "php artisan migrate --force" ;;
    django)              echo "python manage.py migrate" ;;
    rails)               echo "bundle exec rails db:migrate" ;;
    next|express|nestjs|nuxt|fastify|remix)
      if [[ -f "$PROJECT_DIR/prisma/schema.prisma" ]]; then
        echo "npx prisma migrate deploy"
      elif [[ -d "$PROJECT_DIR/migrations" ]] && [[ -f "$PROJECT_DIR/package.json" ]] && grep -q "sequelize" "$PROJECT_DIR/package.json" 2>/dev/null; then
        echo "npx sequelize-cli db:migrate"
      else
        echo ""
      fi
      ;;
    *) echo "" ;;
  esac
}

MIGRATE_CMD=$(resolve_migrate_command)

if [[ -z "$MIGRATE_CMD" ]]; then
  echo "Error: couldn't determine the migration command for this project." >&2
  echo "Pass it explicitly: bash safe_migrate.sh $ENV_ARG $CONFIG_FILE --command \"your migrate command\"" >&2
  exit 2
fi

# ─── Scan for destructive statements in migration files ─────────────────────

DESTRUCTIVE_PATTERN='DROP[[:space:]]+TABLE|DROP[[:space:]]+DATABASE|TRUNCATE|DROP[[:space:]]+COLUMN|DELETE[[:space:]]+FROM[[:space:]]+[A-Za-z_]+[[:space:]]*;'

scan_destructive() {
  local dirs=("$PROJECT_DIR/migrations" "$PROJECT_DIR/db/migrate" "$PROJECT_DIR/prisma/migrations" "$PROJECT_DIR/database/migrations")
  local found=0

  for dir in "${dirs[@]}"; do
    [[ -d "$dir" ]] || continue
    while IFS= read -r file; do
      while IFS=: read -r line_num line_content; do
        [[ -z "$line_num" ]] && continue
        local rel="${file#$PROJECT_DIR/}"
        echo "[DESTRUCTIVE] $rel line $line_num: $(echo "$line_content" | sed 's/^[[:space:]]*//')"
        found=$((found + 1))
      done < <(grep -inE "$DESTRUCTIVE_PATTERN" "$file" 2>/dev/null)
    done < <(find "$dir" -type f \( -name "*.sql" -o -name "*.php" -o -name "*.py" -o -name "*.rb" -o -name "*.js" -o -name "*.ts" \) 2>/dev/null)
  done

  return $found
}

DESTRUCTIVE_FINDINGS=$(scan_destructive)
DESTRUCTIVE_COUNT=$?
DESTRUCTIVE_COUNT=$((DESTRUCTIVE_COUNT % 256))

# ─── Dev migration ────────────────────────────────────────────────────────────

run_dev_migration() {
  echo ""
  echo "=== vibeops db: $APP_NAME (dev) ==="
  echo ""
  echo "Here's what I'm going to do:"
  echo "  1. Run your migration command on dev: $MIGRATE_CMD"
  echo ""
  printf "Type 'yes' to run this, or anything else to cancel: "
  read -r confirm
  case "$confirm" in
    yes|y|YES|Y) : ;;
    *) echo "Cancelled."; exit 0 ;;
  esac

  echo ""
  echo "Running migration on dev..."
  if eval "$MIGRATE_CMD" 2>&1 | sed 's/^/  /'; then
    echo ""
    echo "  ✓ Dev migration complete"
    exit 0
  else
    echo ""
    echo "  ✗ Dev migration failed. See output above."
    exit 1
  fi
}

# ─── Prod migration ───────────────────────────────────────────────────────────

run_prod_migration() {
  echo ""
  echo "=== vibeops db: $APP_NAME (production) ==="
  echo ""

  if [[ "$DB_BACKUPS" != "none" && -n "$DB_BACKUPS" ]]; then
    echo "Before continuing: your database has automatic backups ($DB_BACKUPS) on Railway."
    echo "Double-check a recent backup exists: Railway Dashboard → your database service → Backups."
  else
    echo "Warning: your config shows no automatic backups configured for this database."
    echo "Strongly recommended: take a manual backup via Railway Dashboard before continuing."
  fi
  echo ""

  if [[ "$DESTRUCTIVE_COUNT" -gt 0 ]]; then
    echo "I found statements in your migration files that can permanently delete data or tables:"
    echo ""
    echo "$DESTRUCTIVE_FINDINGS"
    echo ""
    printf "Type I UNDERSTAND THE RISK to continue, or anything else to cancel: "
    read -r risk_confirm
    if [[ "$risk_confirm" != "I UNDERSTAND THE RISK" ]]; then
      echo ""
      echo "Cancelled. No changes made to production."
      exit 0
    fi
    echo ""
  fi

  echo "Ready to run this migration on production: $MIGRATE_CMD"
  echo "This changes your live database schema."
  echo ""
  printf "Type DEPLOY to run this migration on production, or anything else to cancel: "
  read -r prod_confirm
  if [[ "$prod_confirm" != "DEPLOY" ]]; then
    echo ""
    echo "Production migration cancelled. No changes made."
    exit 0
  fi

  echo ""
  echo "Running migration on production..."
  if eval "$MIGRATE_CMD" 2>&1 | sed 's/^/  /'; then
    echo ""
    echo "  ✓ Production migration complete"
    exit 0
  else
    echo ""
    echo "  ✗ Production migration failed. See output above."
    echo "  Your database was not left in a half-migrated state by this script — check your migration tool's own failure handling."
    exit 1
  fi
}

# ─── Main ─────────────────────────────────────────────────────────────────────

if [[ "$TARGET_ENV" == "dev" ]]; then
  run_dev_migration
else
  run_prod_migration
fi
