#!/usr/bin/env bash
# Assertions against a running local platform (after scripts/local-up.sh).
set -euo pipefail
cd "$(dirname "$0")/.."

pass() { echo "PASS  $*"; }
fail() { echo "FAIL  $*" >&2; exit 1; }
retry() { local n=$1; shift; for _ in $(seq 1 "$n"); do "$@" && return 0; sleep 5; done; return 1; }

PF_PIDS=()
cleanup() { for p in "${PF_PIDS[@]:-}"; do kill "$p" 2>/dev/null || true; done; kubectl delete pod np-probe --ignore-not-found --wait=false >/dev/null 2>&1 || true; }
trap cleanup EXIT
pf() { kubectl -n "$1" port-forward "$2" "$3:$4" >/dev/null 2>&1 & PF_PIDS+=($!); sleep 3; }

# 1. Flux objects are healthy and ordered
for ks in infra-controllers infra-configs apps; do
  [[ "$(kubectl -n flux-system get kustomization "$ks" -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}')" == True ]] || fail "kustomization $ks not Ready"
done
[[ "$(kubectl -n flux-system get kustomization apps -o jsonpath='{.spec.dependsOn[0].name}')" == infra-configs ]] || fail "apps does not depend on infra-configs"
pass "Flux kustomizations Ready, apps depends on infra-configs"

# 2. Database is healthy with a primary and a replica
kubectl -n orders wait cluster/orders-db --for=condition=Ready --timeout=300s >/dev/null
[[ "$(kubectl -n orders get cluster orders-db -o jsonpath='{.status.readyInstances}')" == 2 ]] || fail "expected 2 ready instances"
pass "orders-db has 2 ready instances"

# 3. The API works end to end through the database
kubectl -n orders rollout status deploy/orders-api --timeout=120s >/dev/null
pf orders svc/orders-api 18080 80
curl -fsS -X POST localhost:18080/orders -H 'Content-Type: application/json' -d '{"item":"widget","qty":3}' >/dev/null || fail "POST /orders"
curl -fsS 'localhost:18080/orders?item=eq.widget' | grep -q widget || fail "GET /orders did not return the row"
pass "API wrote and read a row through Postgres"

# 4. Alert rules and dashboard are loaded, and Postgres metrics are scraped
pf monitoring svc/kube-prometheus-stack-prometheus 19090 9090
retry 30 bash -c "curl -fsS 'localhost:19090/api/v1/rules' | grep -q PostgresInstanceDown" || fail "alert rules not loaded in Prometheus"
pass "PostgresInstanceDown rule is loaded in Prometheus"
retry 36 bash -c "curl -fsS 'localhost:19090/api/v1/query?query=cnpg_collector_up' | grep -q '\"1\"'" || fail "cnpg_collector_up not scraped"
pass "cnpg_collector_up is 1 (Postgres metrics are scraped)"
pf monitoring svc/kube-prometheus-stack-grafana 13000 80
GPW=$(kubectl -n monitoring get secret kube-prometheus-stack-grafana -o jsonpath='{.data.admin-password}' | base64 -d)
retry 30 bash -c "curl -fsS -u admin:$GPW 'localhost:13000/api/search?query=Postgres' | grep -q cnpg-postgres" || fail "dashboard not in Grafana"
pass "Grafana loaded the Postgres dashboard"

# 5. NetworkPolicy: a pod outside the namespace cannot reach the database
kubectl run np-probe --image=busybox:1.37 --restart=Never --command -- sleep 120 >/dev/null
kubectl wait pod/np-probe --for=condition=Ready --timeout=60s >/dev/null
if kubectl exec np-probe -- nc -z -w 3 orders-db-rw.orders.svc 5432; then fail "default namespace reached Postgres"; fi
pass "a pod in another namespace cannot reach Postgres"

# 6. Drift: delete a managed object, Flux puts it back
kubectl -n orders delete pdb orders-api >/dev/null
flux reconcile kustomization apps --with-source >/dev/null
kubectl -n orders get pdb orders-api >/dev/null || fail "Flux did not restore the PDB"
pass "Flux restored a deleted PodDisruptionBudget"

# 7. Failover: kill the primary, a replica takes over, the API keeps working
OLD=$(kubectl -n orders get cluster orders-db -o jsonpath='{.status.currentPrimary}')
kubectl -n orders delete pod "$OLD" --wait=false >/dev/null
retry 60 bash -c "[[ \$(kubectl -n orders get cluster orders-db -o jsonpath='{.status.currentPrimary}') != $OLD ]]" || fail "no failover"
kubectl -n orders wait cluster/orders-db --for=condition=Ready --timeout=300s >/dev/null
retry 24 curl -fsS 'localhost:18080/orders?item=eq.widget' >/dev/null || { kill "${PF_PIDS[0]}" 2>/dev/null; pf orders svc/orders-api 18080 80; retry 12 curl -fsS 'localhost:18080/orders?item=eq.widget' >/dev/null; } || fail "API down after failover"
pass "primary $OLD replaced and the API still serves reads"

echo "ALL PASSED"
