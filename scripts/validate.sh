#!/usr/bin/env bash
# Render every overlay with kustomize and schema-check the result with kubeconform.
# No cluster needed. CRD schemas come from the Datree CRDs catalog.
set -euo pipefail
cd "$(dirname "$0")/.."

OUT="${RENDER_DIR:-.work/rendered}"
mkdir -p "$OUT"

OVERLAYS=(
  clusters/local clusters/local-oci clusters/aws-dev
  infrastructure/controllers/local infrastructure/controllers/aws-dev
  infrastructure/configs/local infrastructure/configs/aws-dev
  apps/local apps/aws-dev
  recovery/local recovery/aws-dev
)

for o in "${OVERLAYS[@]}"; do
  name="${o//\//_}"
  kubectl kustomize "$o" > "$OUT/$name.yaml"
  echo "rendered $o"
done

kubeconform -strict -summary -ignore-missing-schemas=false \
  -schema-location default \
  -schema-location 'https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json' \
  "$OUT"/*.yaml

# The dashboard must be valid JSON.
python3 -m json.tool infrastructure/configs/base/dashboards/postgres.json >/dev/null
echo "dashboard json ok"
