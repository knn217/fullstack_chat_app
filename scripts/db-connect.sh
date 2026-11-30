#!/usr/bin/env bash
# Connection handle for local tools: the root client certs of the running CockroachDB
# -> ./certs, plus the DATABASE_URL that uses them. Needs: kubectl, and CockroachDB
# deployed by terraform/workloads.
set -euo pipefail

kubectl rollout status statefulset/crdb-cockroachdb --timeout=300s

mkdir -p certs
kubectl get secret crdb-cockroachdb-client-secret -o jsonpath='{.data.ca\.crt}'  | base64 -d > certs/ca.crt
kubectl get secret crdb-cockroachdb-client-secret -o jsonpath='{.data.tls\.crt}' | base64 -d > certs/client.root.crt
kubectl get secret crdb-cockroachdb-client-secret -o jsonpath='{.data.tls\.key}' | base64 -d > certs/client.root.key
chmod 600 certs/client.root.key

cat <<MSG

Ready. Port 26257 is published on localhost by the k3d load balancer (no port-forward needed).
To connect from this machine:
  export DATABASE_URL="postgresql://root@localhost:26257/defaultdb?sslmode=verify-full&sslrootcert=$PWD/certs/ca.crt&sslcert=$PWD/certs/client.root.crt&sslkey=$PWD/certs/client.root.key"
MSG
