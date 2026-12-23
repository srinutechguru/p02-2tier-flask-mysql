##### Run ./scripts/validate.sh (checks all 6 environments) 
##### Run ./scripts/validate.sh dev (checks a single environment)

#!/usr/bin/env bash
# ==============================================================================
# p02-2tier-flask-mysql | Kubernetes Multi-Environment Validator
# Usage:
#   ./scripts/validate.sh          # Validate all 6 environments
#   ./scripts/validate.sh dev      # Validate a single environment
# ==============================================================================
set -euo pipefail

if [ $# -ge 1 ]; then
  ENVS=("$1")
else
  ENVS=("dev" "qa" "perf" "uat" "pre-prod" "prod")
fi

echo "========================================================"
echo " Validating p02-2tier-flask-mysql environments: ${ENVS[*]}"
echo "========================================================"

for env in "${ENVS[@]}"; do
  NS="p02-${env}"
  HOST="p02-${env}.local"
  echo ""
  echo ">>> Checking environment: ${env} (namespace: ${NS})"

  if ! kubectl get namespace "${NS}" >/dev/null 2>&1; then
    echo "  [WARN] Namespace ${NS} does not exist yet. Skipping."
    continue
  fi

  # 1. Check Secret / ExternalSecret
  if kubectl get secret p02-mysql-secret -n "${NS}" >/dev/null 2>&1; then
    echo "  [OK] Secret p02-mysql-secret exists."
  else
    echo "  [FAIL] Secret p02-mysql-secret missing in ${NS}!"
  fi

  if kubectl get externalsecret p02-mysql-secret -n "${NS}" >/dev/null 2>&1; then
    ES_STATUS=$(kubectl get externalsecret p02-mysql-secret -n "${NS}" -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}' || echo "Unknown")
    echo "  [INFO] ExternalSecret Ready: ${ES_STATUS}"
  fi

  # 2. Check PVC
  PVC_STATUS=$(kubectl get pvc p02-mysql-pvc -n "${NS}" -o jsonpath='{.status.phase}' 2>/dev/null || echo "Missing")
  echo "  [INFO] PVC p02-mysql-pvc status: ${PVC_STATUS}"

  # 3. Check Pods
  kubectl get pods -n "${NS}" --no-headers | while read -r line; do
    echo "  [POD] ${line}"
  done

  # 4. Check HPA (perf, prod) & PDB (pre-prod, prod)
  kubectl get hpa -n "${NS}" --no-headers 2>/dev/null | sed 's/^/  [HPA] /' || true
  kubectl get pdb -n "${NS}" --no-headers 2>/dev/null | sed 's/^/  [PDB] /' || true

  # 5. Check Ingress /health endpoint via Traefik
  HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" --max-time 3 -H "Host: ${HOST}" http://localhost/health || echo "000")
  if [ "${HTTP_CODE}" = "200" ]; then
    echo "  [OK] Ingress http://${HOST}/health returned HTTP 200."
  else
    echo "  [WARN] Ingress http://${HOST}/health returned HTTP ${HTTP_CODE} (check Traefik/port-forward)."
  fi
done

echo ""
echo "Validation run completed."
