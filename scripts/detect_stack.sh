#!/usr/bin/env bash
# detect_stack.sh — Stack detector for vibeops
# Usage: bash detect_stack.sh [project_dir]
# Output: JSON to stdout, nothing else
# Exit: always 0 — errors go in the JSON 'error' field

PROJECT_DIR="${1:-.}"
PROJECT_DIR="${PROJECT_DIR%/}"  # strip trailing slash

# ─── State variables ────────────────────────────────────────────────────────
FRAMEWORK="unknown"
RUNTIME="unknown"
BUILD_CMD="null"
START_CMD="null"
PORTS="[]"
HAS_DATABASE="false"
HAS_CACHE="false"
HAS_QUEUE="false"
HAS_EMAIL="false"
CONFIDENCE="low"
MONOREPO="false"
SIGNAL_COUNT=0
ERROR_MSG="null"

SIGNALS_ARR=()
FRAMEWORKS_ARR=()
ENVVARS_SET=()

# ─── Helpers ────────────────────────────────────────────────────────────────

json_escape() {
  local s="$1"
  s="${s//\\/\\\\}"
  s="${s//\"/\\\"}"
  s="${s//$'\n'/\\n}"
  s="${s//$'\r'/\\r}"
  s="${s//$'\t'/\\t}"
  printf '%s' "$s"
}

add_signal() {
  SIGNALS_ARR+=("$1")
  SIGNAL_COUNT=$((SIGNAL_COUNT + 1))
}

set_build() { [[ "$BUILD_CMD" == "null" ]] && BUILD_CMD="$1"; }
set_start() { [[ "$START_CMD" == "null" ]] && START_CMD="$1"; }
set_framework() { [[ "$FRAMEWORK" == "unknown" ]] && FRAMEWORK="$1"; }
set_runtime()   { [[ "$RUNTIME"   == "unknown" ]] && RUNTIME="$1";   }

file_exists() { [[ -f "$PROJECT_DIR/$1" ]]; }
dir_exists()  { [[ -d "$PROJECT_DIR/$1" ]]; }

grep_file() {
  # grep_file pattern file — returns 0 if found, 1 if not; never errors
  grep -q "$1" "$PROJECT_DIR/$2" 2>/dev/null
}

grep_content() {
  # grep_content pattern — grep recursively in project, excluding noise dirs
  grep -r --include="$2" -l "$1" \
    --exclude-dir=node_modules \
    --exclude-dir=.git \
    --exclude-dir=vendor \
    --exclude-dir=venv \
    --exclude-dir=.venv \
    --exclude-dir=__pycache__ \
    --exclude-dir=.next \
    --exclude-dir=dist \
    --exclude-dir=build \
    "$PROJECT_DIR" 2>/dev/null | head -1
}

extract_from_file() {
  # extract_from_file pattern file — print first match
  grep -m1 -oP "$1" "$PROJECT_DIR/$2" 2>/dev/null || true
}

# ─── Env var extraction ──────────────────────────────────────────────────────

extract_env_vars() {
  local tmpvars=()
  local skip_vars="NODE_ENV|PORT|HOST|DEBUG|LOG_LEVEL|HOSTNAME|PWD|PATH|HOME|USER|SHELL"

  # Helper: extract uppercase VAR names from lines matching a pattern
  # Uses -oE and sed to avoid requiring grep -P (PCRE not always available)
  extract_upper_names() {
    # $1 = input (stdin)
    # Extract sequences of [A-Z][A-Z0-9_]+ (at least 2 chars) from each line
    sed 's/[^A-Z0-9_]/ /g' \
    | tr ' ' '\n' \
    | grep -E '^[A-Z][A-Z0-9_]{1,}$' \
    | grep -vE "^($skip_vars)$"
  }

  # JS/TS: lines containing process.env
  while IFS= read -r v; do
    [[ -n "$v" ]] && tmpvars+=("$v")
  done < <(grep -r --include="*.js" --include="*.ts" --include="*.jsx" --include="*.tsx" \
    -h "process\.env" \
    --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=dist --exclude-dir=.next \
    "$PROJECT_DIR" 2>/dev/null \
    | grep -oE "process\.env[.[]+'?\"?[A-Z][A-Z0-9_]*" \
    | grep -oE "[A-Z][A-Z0-9_]{1,}" \
    | grep -vE "^($skip_vars)$" \
    | sort -u)

  # Python: os.environ lines
  while IFS= read -r v; do
    [[ -n "$v" ]] && tmpvars+=("$v")
  done < <(grep -r --include="*.py" -h "os\.environ" \
    --exclude-dir=.git --exclude-dir=venv --exclude-dir=.venv \
    "$PROJECT_DIR" 2>/dev/null \
    | grep -oE "['\"][A-Z][A-Z0-9_]*['\"]" \
    | grep -oE "[A-Z][A-Z0-9_]{1,}" \
    | grep -vE "^($skip_vars)$" \
    | sort -u)

  # PHP: env('VAR'), getenv('VAR'), $_ENV['VAR']
  while IFS= read -r v; do
    [[ -n "$v" ]] && tmpvars+=("$v")
  done < <(grep -r --include="*.php" -h "env(\|getenv(\|\$_ENV\[" \
    --exclude-dir=.git --exclude-dir=vendor \
    "$PROJECT_DIR" 2>/dev/null \
    | grep -oE "['\"][A-Z][A-Z0-9_]*['\"]" \
    | grep -oE "[A-Z][A-Z0-9_]{1,}" \
    | grep -vE "^($skip_vars)$" \
    | sort -u)

  # Ruby: ENV['VAR']
  while IFS= read -r v; do
    [[ -n "$v" ]] && tmpvars+=("$v")
  done < <(grep -r --include="*.rb" -h "ENV\[" \
    --exclude-dir=.git \
    "$PROJECT_DIR" 2>/dev/null \
    | grep -oE "ENV\[['\"][A-Z][A-Z0-9_]*['\"]" \
    | grep -oE "[A-Z][A-Z0-9_]{1,}" \
    | grep -vE "^($skip_vars)$" \
    | sort -u)

  # Go: os.Getenv("VAR")
  while IFS= read -r v; do
    [[ -n "$v" ]] && tmpvars+=("$v")
  done < <(grep -r --include="*.go" -h "os\.Getenv" \
    --exclude-dir=.git \
    "$PROJECT_DIR" 2>/dev/null \
    | grep -oE 'os\.Getenv\("[A-Z][A-Z0-9_]*"' \
    | grep -oE "[A-Z][A-Z0-9_]{1,}" \
    | grep -vE "^($skip_vars)$" \
    | sort -u)

  # .env.example — lines matching VAR= at line start
  if file_exists ".env.example"; then
    while IFS= read -r v; do
      [[ -n "$v" ]] && tmpvars+=("$v")
    done < <(grep -E '^[A-Z][A-Z0-9_]+=' "$PROJECT_DIR/.env.example" 2>/dev/null \
      | grep -oE '^[A-Z][A-Z0-9_]+' \
      | grep -vE "^($skip_vars)$" \
      | sort -u)
  fi

  # Deduplicate and sort
  if [[ ${#tmpvars[@]} -gt 0 ]]; then
    mapfile -t ENVVARS_SET < <(printf '%s\n' "${tmpvars[@]}" | sort -u)
  fi
}

# ─── DB / Cache / Queue / Email signal detection ─────────────────────────────

detect_needs() {
  local dir="$PROJECT_DIR"

  # Database signals
  for pattern in "DATABASE_URL\|DB_URL\|POSTGRES_URL\|MYSQL_URL\|MONGODB_URI" \
                 "sequelize\|Sequelize\|typeorm\|TypeORM\|prisma\|drizzle\|mongoose\|Mongoose" \
                 "ActiveRecord\|SQLAlchemy\|psycopg2\|pg_connect\|mysqli_connect" \
                 "illuminate/database\|doctrine/orm\|peewee\|tortoise" \
                 "\"pg\"\|\"mysql2\"\|\"sqlite3\"\|\"better-sqlite3\""; do
    if grep -r -q "$pattern" \
        --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=vendor \
        --exclude-dir=venv --exclude-dir=.venv \
        "$dir" 2>/dev/null; then
      HAS_DATABASE="true"; break
    fi
  done

  # docker-compose depends_on: db/postgres/mysql
  if file_exists "docker-compose.yml" || file_exists "docker-compose.yaml"; then
    local dc_file=""
    file_exists "docker-compose.yml" && dc_file="$PROJECT_DIR/docker-compose.yml"
    file_exists "docker-compose.yaml" && dc_file="$PROJECT_DIR/docker-compose.yaml"
    if [[ -n "$dc_file" ]]; then
      if grep -qiE "image:\s*(postgres|mysql|mariadb|mongo)" "$dc_file" 2>/dev/null; then
        HAS_DATABASE="true"
      fi
      if grep -qiE "image:\s*redis" "$dc_file" 2>/dev/null; then
        HAS_CACHE="true"
      fi
    fi
  fi

  # Cache signals
  for pattern in "REDIS_URL\|CACHE_URL\|REDIS_HOST" \
                 "ioredis\|\"redis\"\|ioRedis\|Redis()\|^redis" \
                 "predis/predis\|django-redis\|hiredis\|go-redis"; do
    if grep -r -q "$pattern" \
        --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=vendor \
        --exclude-dir=venv --exclude-dir=.venv \
        "$dir" 2>/dev/null; then
      HAS_CACHE="true"; break
    fi
  done

  # Queue signals
  for pattern in "bullmq\|BullMQ\|\"bull\"\|agenda\|bee-queue" \
                 "celery\|dramatiq\|rq\|huey\|QUEUE_URL" \
                 "sidekiq\|Sidekiq\|resque\|Resque\|good_job\|delayed_job" \
                 "laravel/horizon\|php-amqplib\|QUEUE_CONNECTION\|RABBITMQ_URL"; do
    if grep -r -q "$pattern" \
        --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=vendor \
        --exclude-dir=venv --exclude-dir=.venv \
        "$dir" 2>/dev/null; then
      HAS_QUEUE="true"; break
    fi
  done

  # Email signals
  for pattern in "nodemailer\|@sendgrid/mail\|mailgun-js\|postmark\|SES\b" \
                 "SMTP_HOST\|MAIL_HOST\|SENDGRID_API_KEY\|MAILGUN_API_KEY\|SES_ACCESS_KEY" \
                 "swiftmailer\|symfony/mailer\|sendgrid-ruby\|mailgun-ruby" \
                 "django.core.mail\|sendgrid\|mailgun\|boto3.*ses" \
                 "mail.*gem\|action_mailer"; do
    if grep -r -q "$pattern" \
        --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=vendor \
        --exclude-dir=venv --exclude-dir=.venv \
        "$dir" 2>/dev/null; then
      HAS_EMAIL="true"; break
    fi
  done
}

# ─── Port detection ───────────────────────────────────────────────────────────

detect_ports() {
  local ports=()

  # From Dockerfile EXPOSE
  if file_exists "Dockerfile"; then
    while IFS= read -r p; do
      [[ -n "$p" ]] && ports+=("$p")
    done < <(grep -oE 'EXPOSE [0-9]+' "$PROJECT_DIR/Dockerfile" 2>/dev/null \
      | grep -oE '[0-9]+$' || true)
  fi

  # From .env.example PORT=
  if file_exists ".env.example"; then
    local p
    p=$(grep -E '^PORT=' "$PROJECT_DIR/.env.example" 2>/dev/null \
      | grep -oE '[0-9]+$' | head -1)
    [[ -n "$p" ]] && ports+=("$p")
  fi

  # Framework defaults (if no port found yet)
  if [[ ${#ports[@]} -eq 0 ]]; then
    case "$FRAMEWORK" in
      laravel|django|fastapi) ports=(8000) ;;
      express|next|nestjs|fastify|remix|astro) ports=(3000) ;;
      rails|sinatra) ports=(3000) ;;
      flask) ports=(5000) ;;
      gin|fiber|echo|chi|go-stdlib) ports=(8080) ;;
    esac
  fi

  # Build JSON array
  if [[ ${#ports[@]} -gt 0 ]]; then
    local arr="["
    for i in "${!ports[@]}"; do
      [[ $i -gt 0 ]] && arr+=","
      arr+="${ports[$i]}"
    done
    arr+="]"
    PORTS="$arr"
  fi
}

# ─── P1: Dockerfile / docker-compose ─────────────────────────────────────────

detect_docker() {
  if file_exists "Dockerfile"; then
    add_signal "Dockerfile"

    # Runtime from FROM
    local from_line
    from_line=$(grep -m1 "^FROM" "$PROJECT_DIR/Dockerfile" 2>/dev/null || true)
    case "$from_line" in
      *"php:"*)
        local ver; ver=$(echo "$from_line" | grep -oE 'php:[0-9]+\.[0-9]+' | grep -oE '[0-9]+\.[0-9]+' | head -1)
        set_runtime "php-${ver:-8.3}"
        ;;
      *"node:"*)
        local ver; ver=$(echo "$from_line" | grep -oE 'node:[0-9]+' | grep -oE '[0-9]+$' | head -1)
        set_runtime "node-${ver:-20}"
        ;;
      *"python:"*)
        local ver; ver=$(echo "$from_line" | grep -oE 'python:[0-9]+\.[0-9]+' | grep -oE '[0-9]+\.[0-9]+' | head -1)
        set_runtime "python-${ver:-3.12}"
        ;;
      *"ruby:"*)
        local ver; ver=$(echo "$from_line" | grep -oE 'ruby:[0-9]+\.[0-9]+' | grep -oE '[0-9]+\.[0-9]+' | head -1)
        set_runtime "ruby-${ver:-3.3}"
        ;;
      *"golang:"*)
        local ver; ver=$(echo "$from_line" | grep -oE 'golang:[0-9]+\.[0-9]+' | grep -oE '[0-9]+\.[0-9]+' | head -1)
        set_runtime "go-${ver:-1.22}"
        ;;
    esac

    # Build from RUN (take the longest non-trivial RUN line as the build command)
    local build_candidate
    build_candidate=$(grep "^RUN" "$PROJECT_DIR/Dockerfile" 2>/dev/null \
      | grep -v "^RUN apt\|^RUN apk\|^RUN mkdir\|^RUN chmod\|^RUN adduser\|^RUN useradd" \
      | head -1 \
      | sed 's/^RUN //' || true)
    [[ -n "$build_candidate" ]] && set_build "$build_candidate"

    # Start from CMD or ENTRYPOINT
    local start_candidate
    start_candidate=$(grep -E "^(CMD|ENTRYPOINT)" "$PROJECT_DIR/Dockerfile" 2>/dev/null \
      | tail -1 \
      | sed 's/^CMD //; s/^ENTRYPOINT //' \
      | tr -d '[]"' \
      | tr ',' ' ' || true)
    [[ -n "$start_candidate" ]] && set_start "$start_candidate"
  fi

  if file_exists "docker-compose.yml" || file_exists "docker-compose.yaml"; then
    add_signal "docker-compose.yml"
  fi
}

# ─── P2: package.json ─────────────────────────────────────────────────────────

detect_node() {
  file_exists "package.json" || return 0
  add_signal "package.json"

  local pkg="$PROJECT_DIR/package.json"

  # Framework from dependencies
  local fw=""
  if grep -q '"next"' "$pkg" 2>/dev/null; then fw="next"
  elif grep -q '"nuxt"' "$pkg" 2>/dev/null; then fw="nuxt"
  elif grep -q '"@nestjs/core"' "$pkg" 2>/dev/null; then fw="nestjs"
  elif grep -q '"remix"' "$pkg" 2>/dev/null; then fw="remix"
  elif grep -q '"astro"' "$pkg" 2>/dev/null; then fw="astro"
  elif grep -q '"@sveltejs/kit"' "$pkg" 2>/dev/null; then fw="sveltekit"
  elif grep -q '"svelte"' "$pkg" 2>/dev/null; then fw="svelte"
  elif grep -q '"fastify"' "$pkg" 2>/dev/null; then fw="fastify"
  elif grep -q '"express"' "$pkg" 2>/dev/null; then fw="express"
  elif grep -q '"react"' "$pkg" 2>/dev/null; then fw="react"
  elif grep -q '"vue"' "$pkg" 2>/dev/null; then fw="vue"
  fi

  [[ -n "$fw" ]] && set_framework "$fw"

  # Runtime from engines.node — use python/awk to extract JSON value safely
  local node_ver
  node_ver=$(grep '"node"' "$pkg" 2>/dev/null \
    | grep -oE '"node"[[:space:]]*:[[:space:]]*"[^"]+"' \
    | grep -oE '[0-9]+' | head -1)
  [[ -n "$node_ver" ]] && set_runtime "node-$node_ver"
  [[ "$RUNTIME" == "unknown" ]] && set_runtime "node-20"

  # Build and start from scripts — extract value after "start": " or "build": "
  local start_script
  start_script=$(grep '"start"' "$pkg" 2>/dev/null \
    | grep -oE '"start"[[:space:]]*:[[:space:]]*"[^"]+"' \
    | sed 's/.*: *"//; s/"$//' | head -1)
  [[ -n "$start_script" ]] && set_start "$start_script"

  local build_script
  build_script=$(grep '"build"' "$pkg" 2>/dev/null \
    | grep -oE '"build"[[:space:]]*:[[:space:]]*"[^"]+"' \
    | sed 's/.*: *"//; s/"$//' | head -1)
  [[ -n "$build_script" ]] && set_build "$build_script"

  # Framework-specific defaults
  if [[ "$BUILD_CMD" == "null" ]]; then
    case "$FRAMEWORK" in
      next|nuxt|remix|astro|sveltekit) set_build "npm run build" ;;
      *) set_build "npm install" ;;
    esac
  fi
  if [[ "$START_CMD" == "null" ]]; then
    case "$FRAMEWORK" in
      next) set_start "npm start" ;;
      express|fastify|nestjs) set_start "node index.js" ;;
      *) set_start "npm start" ;;
    esac
  fi
}

# ─── P3: composer.json ────────────────────────────────────────────────────────

detect_php() {
  file_exists "composer.json" || return 0
  add_signal "composer.json"

  local comp="$PROJECT_DIR/composer.json"

  if grep -q '"laravel/framework"' "$comp" 2>/dev/null; then
    set_framework "laravel"
    set_build "composer install && npm run build"
    set_start "php artisan serve"
    HAS_DATABASE="true"  # Laravel always has DB wired up
  elif grep -q '"symfony/framework-bundle"' "$comp" 2>/dev/null; then
    set_framework "symfony"
    set_build "composer install"
    set_start "symfony server:start"
  elif grep -q '"slim/slim"' "$comp" 2>/dev/null; then
    set_framework "slim"
    set_build "composer install"
    set_start "php -S 0.0.0.0:8000 -t public"
  elif grep -q '"cakephp/cakephp"' "$comp" 2>/dev/null; then
    set_framework "cakephp"
    set_build "composer install"
    set_start "bin/cake server"
  else
    set_framework "php"
    set_build "composer install"
    set_start "php -S 0.0.0.0:8000"
  fi

  # Runtime from platform.php
  local php_ver
  php_ver=$(grep '"php"' "$comp" 2>/dev/null \
    | grep -oE '"php"[[:space:]]*:[[:space:]]*"[^"]+"' \
    | grep -oE '[0-9]+\.[0-9]+' | head -1)
  if [[ -n "$php_ver" ]]; then
    set_runtime "php-$php_ver"
  else
    # Check for artisan file to confirm Laravel 8+
    file_exists "artisan" && set_runtime "php-8.3" || set_runtime "php-8.2"
  fi

  file_exists "artisan" && add_signal "artisan"
}

# ─── P4: requirements.txt / pyproject.toml ───────────────────────────────────

detect_python() {
  file_exists "requirements.txt" || file_exists "pyproject.toml" || file_exists "setup.py" || return 0

  if file_exists "requirements.txt"; then
    add_signal "requirements.txt"
    local reqs="$PROJECT_DIR/requirements.txt"

    if grep -qi "^django" "$reqs" 2>/dev/null; then
      set_framework "django"
      set_build "pip install -r requirements.txt"
      set_start "python manage.py runserver 0.0.0.0:8000"
    elif grep -qi "^fastapi" "$reqs" 2>/dev/null; then
      set_framework "fastapi"
      set_build "pip install -r requirements.txt"
      set_start "uvicorn main:app --host 0.0.0.0 --port 8000"
    elif grep -qi "^flask" "$reqs" 2>/dev/null; then
      set_framework "flask"
      set_build "pip install -r requirements.txt"
      set_start "flask run --host 0.0.0.0"
    elif grep -qi "^starlette" "$reqs" 2>/dev/null; then
      set_framework "starlette"
      set_build "pip install -r requirements.txt"
      set_start "uvicorn app:app --host 0.0.0.0"
    fi
  fi

  if file_exists "pyproject.toml"; then
    add_signal "pyproject.toml"
    local pyp="$PROJECT_DIR/pyproject.toml"
    if grep -q "django" "$pyp" 2>/dev/null && [[ "$FRAMEWORK" == "unknown" ]]; then
      set_framework "django"
      set_build "pip install ."
      set_start "python manage.py runserver 0.0.0.0:8000"
    fi
  fi

  # Runtime
  local py_ver=""
  if file_exists ".python-version"; then
    py_ver=$(cat "$PROJECT_DIR/.python-version" 2>/dev/null | grep -oE '[0-9]+\.[0-9]+' | head -1)
  fi
  if [[ -z "$py_ver" ]] && file_exists "pyproject.toml"; then
    py_ver=$(grep 'python_requires' "$PROJECT_DIR/pyproject.toml" 2>/dev/null \
      | grep -oE '[0-9]+\.[0-9]+' | head -1)
  fi
  [[ -n "$py_ver" ]] && set_runtime "python-$py_ver" || set_runtime "python-3.12"

  file_exists "manage.py" && add_signal "manage.py"
}

# ─── P5: Gemfile ─────────────────────────────────────────────────────────────

detect_ruby() {
  file_exists "Gemfile" || return 0
  add_signal "Gemfile"

  local gem="$PROJECT_DIR/Gemfile"

  if grep -q "rails" "$gem" 2>/dev/null; then
    set_framework "rails"
    set_build "bundle install && rails assets:precompile"
    set_start "rails server -b 0.0.0.0"
    HAS_DATABASE="true"  # Rails always has DB wired up
  elif grep -q "sinatra" "$gem" 2>/dev/null; then
    set_framework "sinatra"
    set_build "bundle install"
    set_start "ruby app.rb -o 0.0.0.0"
  elif grep -q "hanami" "$gem" 2>/dev/null; then
    set_framework "hanami"
    set_build "bundle install"
    set_start "bundle exec hanami server"
  else
    set_framework "ruby"
    set_build "bundle install"
    set_start "bundle exec ruby app.rb"
  fi

  # Runtime
  local ruby_ver=""
  if file_exists ".ruby-version"; then
    ruby_ver=$(cat "$PROJECT_DIR/.ruby-version" 2>/dev/null | grep -oE '[0-9]+\.[0-9]+' | head -1)
  fi
  [[ -n "$ruby_ver" ]] && set_runtime "ruby-$ruby_ver" || set_runtime "ruby-3.3"
}

# ─── P6: go.mod ──────────────────────────────────────────────────────────────

detect_go() {
  file_exists "go.mod" || return 0
  add_signal "go.mod"

  local gomod="$PROJECT_DIR/go.mod"

  if grep -q "gin-gonic/gin" "$gomod" 2>/dev/null; then
    set_framework "gin"; set_build "go build -o app ."; set_start "./app"
  elif grep -q "gofiber/fiber" "$gomod" 2>/dev/null; then
    set_framework "fiber"; set_build "go build -o app ."; set_start "./app"
  elif grep -q "labstack/echo" "$gomod" 2>/dev/null; then
    set_framework "echo"; set_build "go build -o app ."; set_start "./app"
  elif grep -q "go-chi/chi" "$gomod" 2>/dev/null; then
    set_framework "chi"; set_build "go build -o app ."; set_start "./app"
  else
    set_framework "go-stdlib"; set_build "go build -o app ."; set_start "./app"
  fi

  local go_ver
  go_ver=$(grep -E '^go [0-9]' "$gomod" 2>/dev/null | grep -oE '[0-9]+\.[0-9]+' | head -1)
  [[ -n "$go_ver" ]] && set_runtime "go-$go_ver" || set_runtime "go-1.22"
}

# ─── P7: Fallback signals ─────────────────────────────────────────────────────

detect_fallback() {
  # Procfile
  if file_exists "Procfile"; then
    add_signal "Procfile"
    local web_line
    web_line=$(grep "^web:" "$PROJECT_DIR/Procfile" 2>/dev/null | sed 's/^web: //' | head -1)
    [[ -n "$web_line" ]] && set_start "$web_line"

    grep -q "^worker:" "$PROJECT_DIR/Procfile" 2>/dev/null && HAS_QUEUE="true"
  fi

  # .env.example for needs signals
  if file_exists ".env.example"; then
    add_signal ".env.example"
    local envex="$PROJECT_DIR/.env.example"
    grep -qE "^(DATABASE_URL|DB_URL|POSTGRES_URL|MYSQL_URL)" "$envex" 2>/dev/null && HAS_DATABASE="true"
    grep -qE "^(REDIS_URL|CACHE_URL)" "$envex" 2>/dev/null && HAS_CACHE="true"
    grep -qE "^(QUEUE_URL|RABBITMQ_URL|AMQP_URL)" "$envex" 2>/dev/null && HAS_QUEUE="true"
    grep -qE "^(SMTP_HOST|MAIL_HOST|SENDGRID_API_KEY|MAILGUN_API_KEY|SES_ACCESS_KEY)" "$envex" 2>/dev/null && HAS_EMAIL="true"
  fi

  # Makefile
  if file_exists "Makefile"; then
    add_signal "Makefile"
    local make_start
    make_start=$(grep -E "^(run|start|serve):" "$PROJECT_DIR/Makefile" 2>/dev/null \
      | head -1 | sed 's/.*: *//' | head -1)
    [[ -n "$make_start" ]] && set_start "$make_start"
  fi
}

# ─── Monorepo detection ───────────────────────────────────────────────────────

detect_monorepo() {
  local ecosystem_count=0
  declare -A seen_ecosystems

  # Check for ecosystem files at depth 2 (subdirectories)
  while IFS= read -r f; do
    local subdir
    subdir=$(dirname "$f" | sed "s|$PROJECT_DIR/||")
    local base
    base=$(basename "$f")

    local eco=""
    case "$base" in
      package.json)  eco="node" ;;
      composer.json) eco="php" ;;
      requirements.txt|pyproject.toml) eco="python" ;;
      Gemfile)       eco="ruby" ;;
      go.mod)        eco="go" ;;
    esac

    if [[ -n "$eco" && -z "${seen_ecosystems[$eco]:-}" ]]; then
      seen_ecosystems[$eco]=1
      ecosystem_count=$((ecosystem_count + 1))
      FRAMEWORKS_ARR+=("{\"path\": \"$(json_escape "$subdir")/\", \"ecosystem\": \"$(json_escape "$eco")\"}")
    fi
  done < <(find "$PROJECT_DIR" -maxdepth 2 \
    \( -name "package.json" -o -name "composer.json" -o -name "requirements.txt" \
       -o -name "pyproject.toml" -o -name "Gemfile" -o -name "go.mod" \) \
    -not -path "*/node_modules/*" -not -path "*/.git/*" -not -path "*/vendor/*" 2>/dev/null)

  if [[ $ecosystem_count -gt 1 ]]; then
    MONOREPO="true"
    FRAMEWORK="multiple"
  fi
}

# ─── Confidence scoring ───────────────────────────────────────────────────────

compute_confidence() {
  if [[ $SIGNAL_COUNT -ge 5 ]]; then
    CONFIDENCE="high"
  elif [[ $SIGNAL_COUNT -ge 3 ]]; then
    CONFIDENCE="medium"
  else
    CONFIDENCE="low"
  fi

  # Dockerfile always raises to at least medium
  for s in "${SIGNALS_ARR[@]}"; do
    [[ "$s" == "Dockerfile" ]] && [[ "$CONFIDENCE" == "low" ]] && CONFIDENCE="medium" && break
  done

  # Unknown framework but signals ≥ 3 → medium
  [[ "$FRAMEWORK" == "unknown" && $SIGNAL_COUNT -ge 3 ]] && CONFIDENCE="medium"
}

# ─── JSON builders ────────────────────────────────────────────────────────────

build_string_array() {
  local -n _arr="$1"
  local result="["
  local first=1
  for item in "${_arr[@]}"; do
    [[ $first -eq 0 ]] && result+=","
    result+="\"$(json_escape "$item")\""
    first=0
  done
  result+="]"
  echo "$result"
}

json_string() {
  local val="$1"
  if [[ "$val" == "null" ]]; then
    echo "null"
  else
    echo "\"$(json_escape "$val")\""
  fi
}

# ─── Main ─────────────────────────────────────────────────────────────────────

main() {
  if [[ ! -d "$PROJECT_DIR" ]]; then
    ERROR_MSG="\"Project directory does not exist: $(json_escape "$PROJECT_DIR")\""
    FRAMEWORK="unknown"
    CONFIDENCE="low"
  else
    detect_docker
    detect_node
    detect_php
    detect_python
    detect_ruby
    detect_go
    detect_fallback
    detect_needs
    detect_ports
    extract_env_vars
    compute_confidence

    # Monorepo check (run after single-framework detection)
    if [[ "$FRAMEWORK" == "unknown" || "$FRAMEWORK" != "multiple" ]]; then
      detect_monorepo
    fi
  fi

  local signals_json
  signals_json=$(build_string_array SIGNALS_ARR)

  local envvars_json
  envvars_json=$(build_string_array ENVVARS_SET)

  local frameworks_json
  if [[ ${#FRAMEWORKS_ARR[@]} -gt 0 ]]; then
    local fj="["
    local fi=0
    for f in "${FRAMEWORKS_ARR[@]}"; do
      [[ $fi -gt 0 ]] && fj+=","
      fj+="$f"
      fi=$((fi + 1))
    done
    fj+="]"
    frameworks_json="$fj"
  else
    frameworks_json="[]"
  fi

  cat <<JSON
{
  "framework": $(json_string "$FRAMEWORK"),
  "runtime": $(json_string "$RUNTIME"),
  "build_command": $(json_string "$BUILD_CMD"),
  "start_command": $(json_string "$START_CMD"),
  "ports": $PORTS,
  "env_vars_referenced": $envvars_json,
  "has_database": $HAS_DATABASE,
  "has_cache": $HAS_CACHE,
  "has_queue": $HAS_QUEUE,
  "has_email": $HAS_EMAIL,
  "confidence": $(json_string "$CONFIDENCE"),
  "signals_found": $signals_json,
  "error": $ERROR_MSG,
  "monorepo": $MONOREPO,
  "frameworks": $frameworks_json
}
JSON
}

main
exit 0
