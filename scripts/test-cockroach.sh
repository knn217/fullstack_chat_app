#!/usr/bin/env bash
# Validate the DB from OUTSIDE the cluster, using DATABASE_URL (certs are read from the host paths in the URL).
# Prerequisites (not handled here):
#   - the k3d load balancer publishing 26257 on localhost (created by scripts/k3d-cluster.sh)
#   - DATABASE_URL exported (terraform -chdir=terraform/workloads output -raw database_url)
#   - psql installed (preinstalled on GitHub's ubuntu runners)
set -euo pipefail

: "${DATABASE_URL:?DATABASE_URL is not set, run: terraform -chdir=terraform/workloads output -raw database_url}"

command -v psql >/dev/null \
  || { echo "psql not found (apt install postgresql-client / brew install libpq)" >&2; exit 1; }

(exec 3<>/dev/tcp/127.0.0.1/26257) 2>/dev/null \
  || { echo "nothing listening on localhost:26257, is the k3d cluster up? (scripts/k3d-cluster.sh)" >&2; exit 1; }

trap 'psql "$DATABASE_URL" -X -q -c "DROP TABLE IF EXISTS smoke" >/dev/null 2>&1 || true' EXIT

psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -c "SELECT version()"
psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -f - <<'SQL'
CREATE TABLE smoke (i INT);
INSERT INTO smoke VALUES (1);
SELECT * FROM smoke;
DROP TABLE smoke;
SQL