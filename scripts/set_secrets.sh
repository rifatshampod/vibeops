#!/usr/bin/env bash
# set_secrets.sh — Securely set app secrets on Railway
# Usage: bash set_secrets.sh [dev|prod] [path/to/.infra/config.yml]
# Exit:  0 = all secrets set successfully
#        1 = one or more secrets failed to set
#        2 = prerequisite not met (no CLI, not authenticated, no config)
#
# Security guarantees:
#   - Input is read with 'read -rs' (hidden, no echo, no shell history)
#   - Value variables are unset immediately after use
#   - No secret values are written to any file
#   - No secret values appear in stdout (only names)

ENV="${1:-dev}"
CONFIG_FILE="${2:-.infra/config.yml}"
ERRORS=0

# ─── Validate environment arg ─────────────────────────────────────────────────

case "$ENV" in
  dev|development) ENV="dev" ;;
  prod|production) ENV="production" ;;
  *)
    echo "Error: environment must be 'dev' or 'prod', got: $ENV" >&2
    echo "Usage: bash set_secrets.sh [dev|prod] [config_file]" >&2
    exit 2 ;;
esac

# ─── Validate config file ─────────────────────────────────────────────────────

if [[ ! -f "$CONFIG_FILE" ]]; then
  echo "Error: config file not found: $CONFIG_FILE" >&2
  echo "Run vibeops-configure first to generate .infra/config.yml" >&2
  exit 2
fi

# ─── Parse secret names from config ──────────────────────────────────────────
# Reads the 'secrets:' YAML list without requiring yq or python.
# Handles both inline list: [A, B, C] and block list:
#   - A
#   - B

parse_secrets() {
  local in_secrets=0
  local secrets=()

  while IFS= read -r line; do
    # Detect the secrets: key
    if echo "$line" | grep -qE '^secrets:'; then
      in_secrets=1
      # Check if it's an inline list: secrets: [A, B, C]
      if echo "$line" | grep -qE 'secrets:\s*\['; then
        # Extract inline list items
        local inline
        inline=$(echo "$line" | grep -oE '\[([^]]*)\]' | tr -d '[]' | tr ',' '\n' | sed 's/^\s*//; s/\s*$//')
        while IFS= read -r item; do
          [[ -n "$item" ]] && secrets+=("$item")
        done <<< "$inline"
        in_secrets=0  # done with inline list
      fi
      continue
    fi

    # Inside block list: lines starting with '  - '
    if [[ "$in_secrets" -eq 1 ]]; then
      if echo "$line" | grep -qE '^\s+-\s+'; then
        local name
        name=$(echo "$line" | sed 's/^\s*-\s*//' | sed 's/\s*$//')
        [[ -n "$name" ]] && secrets+=("$name")
      elif echo "$line" | grep -qE '^\S'; then
        # New top-level key — secrets block ended
        in_secrets=0
      fi
    fi
  done < "$CONFIG_FILE"

  printf '%s\n' "${secrets[@]}"
}

mapfile -t SECRET_NAMES < <(parse_secrets)

if [[ ${#SECRET_NAMES[@]} -eq 0 ]]; then
  echo "No secrets found in $CONFIG_FILE"
  echo "Add secret names to the 'secrets:' list in your config, then re-run."
  exit 0
fi

# ─── Check Railway CLI ────────────────────────────────────────────────────────

if ! command -v railway >/dev/null 2>&1; then
  echo "Railway CLI not found."
  echo ""
  echo "Install it:"
  echo "  npm install -g @railway/cli"
  echo "  # or"
  echo "  curl -fsSL https://railway.com/install.sh | sh"
  echo ""
  echo "Then log in:"
  echo "  railway login"
  exit 2
fi

# ─── Check Railway auth ───────────────────────────────────────────────────────

if ! railway whoami >/dev/null 2>&1; then
  echo "Not logged in to Railway."
  echo "Run: railway login"
  exit 2
fi

# ─── Check existing variables ─────────────────────────────────────────────────

echo "Fetching existing variables for environment: $ENV ..."
existing_vars=$(railway variables --environment "$ENV" 2>/dev/null || true)

is_already_set() {
  local name="$1"
  echo "$existing_vars" | grep -qE "^$name\s*=" || echo "$existing_vars" | grep -qE "^$name:"
}

# ─── Collect and set secrets ──────────────────────────────────────────────────

echo ""
echo "Setting secrets for: $ENV"
echo "You'll be prompted for each value. Input is hidden — nothing is saved locally."
echo "─────────────────────────────────────────────────────────────────────────────"

SET_COUNT=0
SKIP_COUNT=0

for name in "${SECRET_NAMES[@]}"; do
  echo ""

  if is_already_set "$name"; then
    printf "  %s is already set. Overwrite? [y/N] " "$name"
    read -r overwrite
    case "$overwrite" in
      y|Y|yes|YES)
        : ;;  # continue to prompt for value
      *)
        echo "  Skipping $name"
        SKIP_COUNT=$((SKIP_COUNT + 1))
        continue ;;
    esac
  fi

  # Read value with hidden input
  printf "  Enter value for %s (hidden): " "$name"
  read -rs secret_value
  echo ""  # newline after hidden input

  if [[ -z "$secret_value" ]]; then
    echo "  No value entered — skipping $name"
    SKIP_COUNT=$((SKIP_COUNT + 1))
    unset secret_value
    continue
  fi

  # Set on Railway — value passed via printf to avoid shell history exposure
  if printf '%s' "$secret_value" | railway variables set "$name=$(cat -)" --environment "$ENV" >/dev/null 2>&1; then
    echo "  ✓ $name set"
    SET_COUNT=$((SET_COUNT + 1))
  else
    # Fallback: try direct assignment (some Railway CLI versions differ)
    if railway variables set "${name}=${secret_value}" --environment "$ENV" >/dev/null 2>&1; then
      echo "  ✓ $name set"
      SET_COUNT=$((SET_COUNT + 1))
    else
      echo "  ✗ Failed to set $name (Railway CLI error)"
      ERRORS=$((ERRORS + 1))
    fi
  fi

  # Immediately clear the value from memory
  unset secret_value
done

# ─── Summary ─────────────────────────────────────────────────────────────────

echo ""
echo "─────────────────────────────────────────────────────────────────────────────"
echo "Done."
echo "  Set:     $SET_COUNT secret(s)"
echo "  Skipped: $SKIP_COUNT secret(s)"
[[ "$ERRORS" -gt 0 ]] && echo "  Errors:  $ERRORS secret(s) — check Railway CLI output above"
echo ""

if [[ "$ERRORS" -gt 0 ]]; then
  echo "Some secrets failed to set. Check your Railway CLI auth and project link:"
  echo "  railway whoami"
  echo "  railway status"
  exit 1
fi

exit 0
