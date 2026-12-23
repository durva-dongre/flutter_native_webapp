#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORKER_DIR="$(cd "$SCRIPT_DIR/../worker" && pwd)"
ENV_FILE="$(cd "$SCRIPT_DIR/.." && pwd)/.env"

# Plain, single-line secrets — safe to carry through .env + `source` + bash
# variable expansion, because none of them contain embedded newlines,
# backslash escapes, or characters bash's parser/expander will touch.
SECRET_NAMES=(
  MAGIC_LINK_SECRET
  PHONE_TOKEN_SECRET
  STUDENT_TOKEN_SECRET
  SCHOOL_TOKEN_SECRET
  GALLERY_SCOPE_TOKEN_SECRET
  INTERNAL_API_SECRET
  FRAPPE_BASE_URL
  FRAPPE_API_KEY
  FRAPPE_API_SECRET
  AI_PROVIDER_API_KEY
  BQ_PROJECT_ID
  R2_ACCESS_KEY_ID
  R2_SECRET_ACCESS_KEY
  GNANI_API_KEY
  TTS_R2_ACCESS_KEY_ID
  TTS_R2_SECRET_ACCESS_KEY
)

# BUGFIX: GCS_SERVICE_ACCOUNT_JSON and BQ_SERVICE_ACCOUNT_JSON were previously
# included in SECRET_NAMES above and pushed the same way as every plain
# secret: `source`d out of .env as a bash variable, then
# `printf '%s' "$value" | wrangler secret put ...`.
#
# ROOT CAUSE of the GCS SignatureDoesNotMatch bug: these two values are JSON
# service-account key blobs whose `private_key` field contains embedded `\n`
# escape sequences (that's the normal, correct way a PEM private key is
# represented inside a JSON string). A .env file holds that JSON as one
# line, e.g.:
#
#   GCS_SERVICE_ACCOUNT_JSON={"type":"service_account","private_key":"-----BEGIN PRIVATE KEY-----\nMIIEv...\n-----END PRIVATE KEY-----\n",...}
#
# When bash's `source` (via `set -a` + `source "$ENV_FILE"`) parses that
# line, bash performs its own quote/backslash/variable processing on the
# value, depending on how it's quoted in the file. This can silently mangle
# the `\n` sequences inside private_key (e.g. collapsing `\n` into a literal
# newline, or dropping backslashes) *before* wrangler ever sees the string.
# The resulting secret still parses as valid JSON and the PEM still
# "imports" without error (importRsaPrivateKey strips all whitespace
# including newlines before decoding base64), but the underlying DER bytes
# are silently corrupted -- producing a key that LOOKS fine but signs wrong,
# which is exactly what GCS's SignatureDoesNotMatch 403 looks like from the
# outside, with no other symptom anywhere else in the signing code.
#
# FIX: these two JSON secrets are no longer read through .env / bash
# variable expansion at all. They are read directly from raw JSON key files
# on disk (one `cat` each, no shell interpolation of their contents in
# between) and piped straight to `wrangler secret put`, so bash's parser
# never touches the bytes inside private_key. File paths are configured via
# .env (GCS_SERVICE_ACCOUNT_JSON_FILE / BQ_SERVICE_ACCOUNT_JSON_FILE) instead
# of the JSON blob itself.
JSON_FILE_SECRETS=(
  "GCS_SERVICE_ACCOUNT_JSON:GCS_SERVICE_ACCOUNT_JSON_FILE"
  "BQ_SERVICE_ACCOUNT_JSON:BQ_SERVICE_ACCOUNT_JSON_FILE"
)

# Which wrangler config file to use for every wrangler invocation below.
# Defaults to the production file; --test switches this to wrangler.test.toml
# (also mirrored by WRANGLER_CONFIG so patch_toml's python helper and any
# future addition can read it without re-parsing args).
WRANGLER_CONFIG="wrangler.toml"

usage() {
  cat <<'EOF'
Usage: deploy_worker.sh [options]

Options:
  --secrets          Push every secret in SECRET_NAMES from .env via `wrangler secret put`,
                     plus the JSON key-file secrets (see JSON_FILE_SECRETS) read directly
                     from disk.
  --deploy           Deploy after --secrets (or on its own, without --secrets).
  --skip-typecheck   Skip `tsc --noEmit` before deploying.
  --dry-run-only     Run `wrangler deploy --dry-run` and stop — never a real deploy.
  --patch-toml       Fill in database_id / R2_ACCOUNT_ID placeholders in the toml
                     from CF_D1_DATABASE_ID / CF_R2_ACCOUNT_ID in .env.
  --test             Target wrangler.test.toml instead of wrangler.toml for every
                     wrangler command in this run (secrets, patch-toml, deploy).
  -h, --help         Show this help.

.env additions for JSON key-file secrets (replaces the old inline-JSON vars):
  GCS_SERVICE_ACCOUNT_JSON_FILE=/absolute/path/to/gcs-service-account.json
  BQ_SERVICE_ACCOUNT_JSON_FILE=/absolute/path/to/bq-service-account.json

These must point at the raw .json key files exactly as downloaded from the
GCP console — do not paste their contents into .env as a value.
EOF
}

require_env_file() {
  if [ ! -f "$ENV_FILE" ]; then
    echo "ERROR: .env not found at $ENV_FILE" >&2
    exit 1
  fi
}

load_env() {
  require_env_file
  set -a
  # shellcheck disable=SC1090
  source "$ENV_FILE"
  set +a
}

push_plain_secrets() {
  local missing=()
  for key in "${SECRET_NAMES[@]}"; do
    local value="${!key:-}"
    if [ -z "$value" ]; then
      missing+=("$key")
      continue
    fi
    printf '%s' "$value" | npx wrangler secret put "$key" --config "$WRANGLER_CONFIG" >/dev/null
  done

  if [ "${#missing[@]}" -gt 0 ]; then
    echo "WARNING: the following secrets were not set in $ENV_FILE and were skipped:" >&2
    printf '  - %s\n' "${missing[@]}" >&2
  fi
}

# Pushes each JSON_FILE_SECRETS entry straight from its file on disk via
# `cat`, never through a bash variable holding the JSON content itself — this
# is the fix: the file's raw bytes go directly into wrangler's stdin pipe
# with no bash quote/escape processing of the JSON content in between.
push_json_file_secrets() {
  local missing=()
  for entry in "${JSON_FILE_SECRETS[@]}"; do
    local secret_name="${entry%%:*}"
    local file_var_name="${entry##*:}"
    local file_path="${!file_var_name:-}"

    if [ -z "$file_path" ]; then
      missing+=("$file_var_name (for secret $secret_name)")
      continue
    fi
    if [ ! -f "$file_path" ]; then
      echo "ERROR: $file_var_name points at a file that does not exist: $file_path" >&2
      exit 1
    fi

    # Sanity-check it's actually valid JSON before pushing, so a bad path or
    # a corrupted download fails loudly here instead of silently producing
    # another SignatureDoesNotMatch later.
    if command -v python3 >/dev/null 2>&1; then
      if ! python3 -c "import json,sys; json.load(open(sys.argv[1]))" "$file_path" 2>/dev/null; then
        echo "ERROR: $file_path is not valid JSON — refusing to push as $secret_name" >&2
        exit 1
      fi
    fi

    cat "$file_path" | npx wrangler secret put "$secret_name" --config "$WRANGLER_CONFIG" >/dev/null
    echo "Pushed $secret_name from $file_path" >&2
  done

  if [ "${#missing[@]}" -gt 0 ]; then
    echo "WARNING: the following JSON key-file vars were not set in $ENV_FILE and were skipped:" >&2
    printf '  - %s\n' "${missing[@]}" >&2
  fi
}

push_secrets() {
  load_env
  cd "$WORKER_DIR"

  push_plain_secrets
  push_json_file_secrets

  npx wrangler secret list --config "$WRANGLER_CONFIG"
}

patch_toml() {
  load_env
  cd "$WORKER_DIR"

  local toml="$WRANGLER_CONFIG"
  local tmp
  tmp="$(mktemp)"

  CF_ACCOUNT_ID="${CF_ACCOUNT_ID:-}" \
  CF_D1_DATABASE_ID="${CF_D1_DATABASE_ID:-}" \
  CF_R2_ACCOUNT_ID="${CF_R2_ACCOUNT_ID:-}" \
  python3 - "$toml" "$tmp" <<'PYEOF'
import os, re, sys

src_path, dst_path = sys.argv[1], sys.argv[2]
with open(src_path) as f:
    content = f.read()

replacements = {
    "database_id": os.environ.get("CF_D1_DATABASE_ID", ""),
    "R2_ACCOUNT_ID": os.environ.get("CF_R2_ACCOUNT_ID", ""),
}

for key, value in replacements.items():
    pattern = re.compile(rf'^({re.escape(key)}\s*=\s*)""', re.MULTILINE)
    content = pattern.sub(lambda m: f'{m.group(1)}"{value}"', content)

with open(dst_path, "w") as f:
    f.write(content)
PYEOF

  mv "$tmp" "$toml"

  if [ -n "${CF_ACCOUNT_ID:-}" ]; then
    export CLOUDFLARE_ACCOUNT_ID="$CF_ACCOUNT_ID"
  fi
}

run_deploy() {
  local skip_typecheck="$1"
  local dry_run_only="$2"

  cd "$WORKER_DIR"

  npm install

  if [ "$skip_typecheck" != "true" ]; then
    npx tsc --noEmit
  fi

  npx wrangler deploy --config "$WRANGLER_CONFIG" --dry-run

  if [ "$dry_run_only" = "true" ]; then
    return 0
  fi

  npx wrangler deploy --config "$WRANGLER_CONFIG"
}

DO_SECRETS=false
ALSO_DEPLOY=false
SKIP_TYPECHECK=false
DRY_RUN_ONLY=false
PATCH_TOML=false

while [ $# -gt 0 ]; do
  case "$1" in
    --secrets) DO_SECRETS=true ;;
    --deploy) ALSO_DEPLOY=true ;;
    --skip-typecheck) SKIP_TYPECHECK=true ;;
    --dry-run-only) DRY_RUN_ONLY=true ;;
    --patch-toml) PATCH_TOML=true ;;
    --test) WRANGLER_CONFIG="wrangler.test.toml" ;;
    -h|--help) usage; exit 0 ;;
    *) usage; exit 1 ;;
  esac
  shift
done

echo "Using config: $WRANGLER_CONFIG" >&2

if [ "$PATCH_TOML" = "true" ]; then
  patch_toml
fi

if [ "$DO_SECRETS" = "true" ]; then
  push_secrets
  if [ "$ALSO_DEPLOY" != "true" ]; then
    exit 0
  fi
fi

run_deploy "$SKIP_TYPECHECK" "$DRY_RUN_ONLY"