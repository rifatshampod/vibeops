#!/usr/bin/env bash
# leak_scan.sh — Secret leak detector for vibeops
# Usage: bash leak_scan.sh [--staged|--all] [project_dir]
# Exit:  0 = clean (no leaks found)
#        1 = leaks found (list printed to stdout)
#        2 = error (git not available, path invalid, etc.)
#
# DO NOT use set -e — exit codes are intentional and controlled.

MODE="staged"   # default: only scan git-staged files
PROJECT_DIR="."
FOUND=0

# ─── Argument parsing ─────────────────────────────────────────────────────────

for arg in "$@"; do
  case "$arg" in
    --staged) MODE="staged" ;;
    --all)    MODE="all" ;;
    -*)       echo "Unknown flag: $arg" >&2; exit 2 ;;
    *)        PROJECT_DIR="$arg" ;;
  esac
done

PROJECT_DIR="${PROJECT_DIR%/}"

if [[ ! -d "$PROJECT_DIR" ]]; then
  echo "[leak_scan] Error: directory does not exist: $PROJECT_DIR" >&2
  exit 2
fi

# ─── Known false-positive exclusions ─────────────────────────────────────────
# These patterns look like secrets but are not — skip lines matching these.

is_false_positive() {
  local line="$1"
  # UUIDs: xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
  echo "$line" | grep -qE '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' && return 0
  # npm/yarn integrity hashes: sha512-XXXXX or sha256-XXXXX
  echo "$line" | grep -qE '(sha512|sha256|sha1)-[A-Za-z0-9+/=]{20,}' && return 0
  # package-lock resolved URLs / integrity fields
  echo "$line" | grep -qE '"(integrity|resolved)"' && return 0
  # Common hash-looking but harmless: git commit SHAs in lock files
  echo "$line" | grep -qE '"(version|checksum|hash)":' && return 0
  # Base64-encoded public keys or certificates (long lines in .pem files are OK — the file itself is flagged)
  # Yarn v2 checksums
  echo "$line" | grep -qE 'checksum:' && return 0
  return 1
}

# ─── Secret patterns ──────────────────────────────────────────────────────────

# Scans a single file for secret patterns.
# Prints findings to stdout. Increments FOUND for each finding.
scan_file() {
  local file="$1"
  local rel_path="${file#$PROJECT_DIR/}"

  # Skip binary files
  if file "$file" 2>/dev/null | grep -q "binary"; then
    return
  fi

  # Skip lock files and generated files — too many false positives
  case "$rel_path" in
    package-lock.json|yarn.lock|pnpm-lock.yaml|Gemfile.lock|composer.lock|\
    *.lock|*.min.js|*.min.css|*.map)
      return ;;
  esac

  local line_num=0
  while IFS= read -r line || [[ -n "$line" ]]; do
    line_num=$((line_num + 1))

    # Skip empty lines and comments
    [[ -z "$line" ]] && continue
    echo "$line" | grep -qE '^\s*#' && continue

    # Check false positives first
    is_false_positive "$line" && continue

    # ── Pattern 1: OpenAI-style API keys ──
    if echo "$line" | grep -qE 'sk-[A-Za-z0-9]{20,}'; then
      echo "[LEAK] $rel_path line $line_num: API key pattern (sk-...)"
      FOUND=$((FOUND + 1))
    fi

    # ── Pattern 2: GitHub Personal Access Token ──
    if echo "$line" | grep -qE 'gh[ps]_[A-Za-z0-9]{36}'; then
      echo "[LEAK] $rel_path line $line_num: GitHub token (ghp_/ghs_)"
      FOUND=$((FOUND + 1))
    fi

    # ── Pattern 3: AWS Access Key ──
    if echo "$line" | grep -qE 'AKIA[0-9A-Z]{16}'; then
      echo "[LEAK] $rel_path line $line_num: AWS access key (AKIA...)"
      FOUND=$((FOUND + 1))
    fi

    # ── Pattern 4: Generic high-entropy assignment (VAR=value) ──
    # Matches: VARNAME=<value with mixed chars, length >= 20>
    # The value must contain: uppercase, lowercase, and either digit or symbol
    if echo "$line" | grep -qE '^[A-Z_][A-Z0-9_]*\s*=\s*.{20,}'; then
      local val
      val=$(echo "$line" | sed 's/^[A-Z_][A-Z0-9_]*\s*=\s*//')
      # Require mixed character classes to avoid flagging plain text
      local has_upper has_lower has_digit_or_sym
      has_upper=$(echo "$val" | grep -c '[A-Z]' 2>/dev/null || echo 0)
      has_lower=$(echo "$val" | grep -c '[a-z]' 2>/dev/null || echo 0)
      has_digit_or_sym=$(echo "$val" | grep -c '[0-9+/=!@#$%^&*]' 2>/dev/null || echo 0)
      if [[ "$has_upper" -gt 0 && "$has_lower" -gt 0 && "$has_digit_or_sym" -gt 0 ]]; then
        # Skip known safe patterns that look like secrets but aren't
        if ! echo "$val" | grep -qE '^(true|false|null|undefined|localhost|example\.com|your[-_]|<|http)'; then
          echo "[LEAK] $rel_path line $line_num: High-entropy value assigned to secret-looking variable"
          FOUND=$((FOUND + 1))
        fi
      fi
    fi

    # ── Pattern 5: JWT token (three base64 segments) ──
    if echo "$line" | grep -qE 'eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+'; then
      echo "[LEAK] $rel_path line $line_num: JWT token"
      FOUND=$((FOUND + 1))
    fi

    # ── Pattern 6: Private key marker ──
    if echo "$line" | grep -qiE -- 'BEGIN.*(RSA |EC |OPENSSH |DSA )?PRIVATE KEY'; then
      echo "[LEAK] $rel_path line $line_num: Private key block"
      FOUND=$((FOUND + 1))
    fi

    # ── Pattern 7: Database connection string with credentials ──
    if echo "$line" | grep -qE '(postgres|mysql|mongodb|redis)://[^:]+:[^@]+@'; then
      echo "[LEAK] $rel_path line $line_num: Database connection string with credentials"
      FOUND=$((FOUND + 1))
    fi

  done < "$file"
}

# ─── Sensitive file name detection ───────────────────────────────────────────

check_sensitive_filename() {
  local file="$1"
  local rel_path="${file#$PROJECT_DIR/}"
  local base
  base=$(basename "$file")

  # .env file variants
  case "$base" in
    .env|.env.local|.env.production|.env.staging|.env.test|.env.development)
      echo "[LEAK] $rel_path: .env file should not be committed (add to .gitignore)"
      FOUND=$((FOUND + 1))
      return ;;
  esac
  echo "$base" | grep -qE '^\.env\.' && {
    echo "[LEAK] $rel_path: .env variant file should not be committed"
    FOUND=$((FOUND + 1))
    return
  }

  # Key and certificate files
  case "$base" in
    *.pem|*.key|*.p12|*.pfx|id_rsa|id_ed25519|id_dsa|id_ecdsa)
      echo "[LEAK] $rel_path: Private key or certificate file"
      FOUND=$((FOUND + 1)) ;;
  esac
}

# ─── Mode: staged ────────────────────────────────────────────────────────────

scan_staged() {
  if ! command -v git >/dev/null 2>&1; then
    echo "[leak_scan] Warning: git not found — cannot scan staged files. Use --all to scan full project." >&2
    exit 2
  fi

  # Check if we're in a git repo
  if ! git -C "$PROJECT_DIR" rev-parse --git-dir >/dev/null 2>&1; then
    echo "[leak_scan] Warning: $PROJECT_DIR is not a git repository. Use --all to scan full project." >&2
    exit 2
  fi

  # Get list of staged files
  local staged_files
  mapfile -t staged_files < <(git -C "$PROJECT_DIR" diff --cached --name-only 2>/dev/null)

  if [[ ${#staged_files[@]} -eq 0 ]]; then
    exit 0  # Nothing staged — clean
  fi

  for rel_file in "${staged_files[@]}"; do
    local full_path="$PROJECT_DIR/$rel_file"
    [[ -f "$full_path" ]] || continue
    check_sensitive_filename "$full_path"
    scan_file "$full_path"
  done
}

# ─── Mode: all ───────────────────────────────────────────────────────────────

scan_all() {
  local exclude_dirs=(
    "node_modules" ".git" "vendor" "venv" ".venv" "__pycache__"
    ".next" "dist" "build" ".turbo" ".cache" "coverage"
  )

  # Build find exclusion args
  local find_args=("$PROJECT_DIR" -type f)
  for d in "${exclude_dirs[@]}"; do
    find_args+=("!" "-path" "*/$d/*")
  done

  # Also exclude common lock files and minified files
  find_args+=("!" "-name" "*.lock")
  find_args+=("!" "-name" "package-lock.json")
  find_args+=("!" "-name" "yarn.lock")
  find_args+=("!" "-name" "*.min.js")
  find_args+=("!" "-name" "*.min.css")
  find_args+=("!" "-name" "*.map")

  while IFS= read -r file; do
    check_sensitive_filename "$file"
    scan_file "$file"
  done < <(find "${find_args[@]}" 2>/dev/null)
}

# ─── Main ─────────────────────────────────────────────────────────────────────

case "$MODE" in
  staged) scan_staged ;;
  all)    scan_all ;;
esac

if [[ "$FOUND" -gt 0 ]]; then
  echo ""
  echo "[leak_scan] Found $FOUND potential secret(s). Fix before deploying."
  exit 1
fi

exit 0
