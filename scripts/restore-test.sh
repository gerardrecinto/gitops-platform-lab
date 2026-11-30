#!/usr/bin/env bash
# Prove a backup is restorable: write a row, back up, add a later row, restore into a new
# cluster from the object store, and check both rows are there.
set -euo pipefail
cd "$(dirname "$0")/.."

NS=orders
psql_primary() { kubectl -n "$NS" exec "$(kubectl -n "$NS" get cluster orders-db -o jsonpath='{.status.currentPrimary}')" -c postgres -- psql -U postgres -d orders -tAc "$1"; }

echo "1. write a row before the backup"
psql_primary "INSERT INTO orders(item, qty) VALUES ('before-backup', 1)"

echo "2. take a backup and wait for it"
NAME="restore-test-$(date +%s)"
kubectl -n "$NS" apply -f - <<Y
apiVersion: postgresql.cnpg.io/v1
kind: Backup
metadata:
  name: $NAME
  namespace: $NS
spec:
  cluster:
    name: orders-db
Y
kubectl -n "$NS" wait "backup/$NAME" --for=jsonpath='{.status.phase}'=completed --timeout=300s

echo "3. write a row after the backup, then force the WAL segment out to the archive"
psql_primary "INSERT INTO orders(item, qty) VALUES ('after-backup', 2)"
psql_primary "SELECT pg_switch_wal()" >/dev/null
sleep 20

echo "4. restore into a new cluster"
kubectl delete cluster orders-db-restored -n "$NS" --ignore-not-found --wait=true
kubectl apply -k recovery/local
kubectl -n "$NS" wait cluster/orders-db-restored --for=condition=Ready --timeout=600s

echo "5. check the restored data"
RESTORED=$(kubectl -n "$NS" get cluster orders-db-restored -o jsonpath='{.status.currentPrimary}')
got=$(kubectl -n "$NS" exec "$RESTORED" -c postgres -- psql -U postgres -d orders -tAc "SELECT string_agg(item, ',' ORDER BY id) FROM orders WHERE item IN ('before-backup','after-backup')")
echo "restored rows: $got"
[[ "$got" == *before-backup* && "$got" == *after-backup* ]] || { echo "FAIL: restored data is missing rows" >&2; exit 1; }

kubectl delete -k recovery/local --wait=false >/dev/null
echo "restore OK"
