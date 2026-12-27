#!/usr/bin/env bash
# Starts a database MCP server for Claude Code. No host, user or password is stored here:
# the connection string is read at start from ~/.config/claude-db/<product>.env (chmod 600).
#
#   db-mcp.sh <product> <db-id> <read|write>
#
# For each database <ID> (upper case) the .env file has:
#   DB_<ID>_KIND=postgres|mongo
#   DB_<ID>_DSN=...          connection string, ideally for a read-only role
#   DB_<ID>_WRITE_DSN=...    separate role, required for write mode
#
# read  - Postgres: DBHub with readonly=true, max 1000 rows. Mongo: read-only mode.
# write - the same without read-only. Dropping databases and collections stays disabled in Mongo.
set -euo pipefail

DBHUB_PKG="@bytebase/dbhub@1.5.1"
MONGO_PKG="mongodb-mcp-server@3.2.2"

product="${1:?product}"; id="${2:?db-id}"; mode="${3:?read|write}"
case "$mode" in read|write) ;; *) echo "mode: read|write" >&2; exit 64 ;; esac
ID=$(printf '%s' "$id" | tr '[:lower:]-' '[:upper:]_')

cfg="$HOME/.config/claude-db/$product.env"
[ -f "$cfg" ] || { echo "missing $cfg" >&2; exit 66; }
set -a; # shellcheck disable=SC1090
. "$cfg"; set +a

get() { local v="DB_${ID}_$1"; printf '%s' "${!v:-}"; }
KIND=$(get KIND)
if [ "$mode" = write ]; then DSN=$(get WRITE_DSN); else DSN=$(get DSN); fi
[ -n "$KIND" ] || { echo "DB_${ID}_KIND is not set in $cfg" >&2; exit 66; }
[ -n "$DSN" ] || { echo "no connection string for $mode mode in $cfg" >&2; exit 66; }

tmp=$(mktemp -d "${TMPDIR:-/tmp}/db-mcp.XXXXXX"); chmod 700 "$tmp"
cleanup() { rm -f "$tmp/dbhub.toml"; rmdir "$tmp" 2>/dev/null || true; }
trap cleanup EXIT INT TERM

case "$KIND" in
  postgres)
    ro=$([ "$mode" = read ] && echo true || echo false)
    export DBHUB_DSN="$DSN"
    cat > "$tmp/dbhub.toml" <<EOF
[[sources]]
id = "$id"
dsn = "\${DBHUB_DSN}"
query_timeout = 60

[[tools]]
name = "execute_sql"
source = "$id"
readonly = $ro
max_rows = 1000
EOF
    npx -y "$DBHUB_PKG" --config "$tmp/dbhub.toml" --transport stdio <&0 &
    ;;
  mongo)
    export MDB_MCP_CONNECTION_STRING="$DSN" MDB_MCP_TELEMETRY=disabled DO_NOT_TRACK=1
    export MDB_MCP_DISABLED_TOOLS="atlas,atlas-local-create-deployment,atlas-local-delete-deployment,atlas-local-connect-deployment,drop-database,drop-collection"
    [ "$mode" = read ] && export MDB_MCP_READ_ONLY=true
    npx -y "$MONGO_PKG" <&0 &
    ;;
  *) echo "KIND: postgres|mongo" >&2; exit 64 ;;
esac
child=$!
wait "$child"
