#!/usr/bin/env bash
# Create a kind cluster, install Flux, and let Flux build the platform.
#   scripts/local-up.sh          Flux pulls from GitHub (needs the repo pushed, branch main).
#   scripts/local-up.sh --oci    Flux pulls this working tree from a local registry.
#                                Use it to test changes you have not pushed.
set -euo pipefail
cd "$(dirname "$0")/.."

CLUSTER="${CLUSTER:-platform-lab}"
MODE=git
[[ "${1:-}" == "--oci" ]] && MODE=oci

for t in docker kind kubectl flux; do
  command -v "$t" >/dev/null || { echo "missing tool: $t" >&2; exit 1; }
done
docker info >/dev/null 2>&1 || { echo "Docker is not running. Start it and retry." >&2; exit 1; }

if ! kind get clusters 2>/dev/null | grep -qx "$CLUSTER"; then
  kind create cluster --name "$CLUSTER" --wait 120s
fi
kubectl config use-context "kind-$CLUSTER" >/dev/null

# The patched controllers need no node-level components, so install only what is used.
flux install --components source-controller,kustomize-controller,helm-controller >/dev/null
kubectl -n flux-system wait deploy --all --for=condition=Available --timeout=180s

if [[ "$MODE" == oci ]]; then
  docker inspect kind-registry >/dev/null 2>&1 || \
    docker run -d --restart=always -p 127.0.0.1:5001:5000 --network bridge --name kind-registry registry:2.8.3 >/dev/null
  docker network connect kind kind-registry 2>/dev/null || true
  flux push artifact oci://localhost:5001/platform:local \
    --path=. --source=local --revision=local/"$(date +%s)" \
    --ignore-paths=".git/,.work/,**/.terraform/,*.tfstate*" >/dev/null
  kubectl apply -k clusters/local-oci
else
  kubectl apply -k clusters/local
fi

echo "Flux is reconciling. This pulls three Helm charts and takes several minutes."
for ks in infra-controllers infra-configs apps; do
  kubectl -n flux-system wait "kustomization/$ks" --for=condition=Ready --timeout=20m
  echo "ready: $ks"
done
echo "Platform is up. Run scripts/test.sh to check it."
