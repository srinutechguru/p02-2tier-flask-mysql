#### Note: Safely updates the newTag: in a target Kustomize overlay and prints the git diff so you can review before committing and pushing to ArgoCD.
#### Note: Running kubectl kustomize "${OVERLAY_DIR}" > /dev/null catches any YAML indentation errors before you commit to Git.

#!/usr/bin/env bash
# ==============================================================================
# p02-2tier-flask-mysql | Image Tag Promotion Script (GitOps)
# Usage:
#   ./scripts/promote.sh <env> <image_tag>
# Example:
#   ./scripts/promote.sh qa v1.0.5-9f8e7d6
#   ./scripts/promote.sh prod v1.0.5-9f8e7d6
# ==============================================================================
set -euo pipefail

if [ $# -ne 2 ]; then
  echo "Usage: $0 <dev|qa|perf|uat|pre-prod|prod> <image_tag>"
  exit 1
fi

TARGET_ENV="$1"
IMAGE_TAG="$2"
IMAGE_REPO="srinutechguru/p02-flask-app"
OVERLAY_DIR="k8s/overlays/${TARGET_ENV}"
KUST_FILE="${OVERLAY_DIR}/kustomization.yaml"

if [ ! -f "${KUST_FILE}" ]; then
  echo "ERROR: ${KUST_FILE} not found."
  exit 1
fi

# Update image tag using kustomize CLI if installed, otherwise sed fallback
if command -v kustomize >/dev/null 2>&1; then
  (cd "${OVERLAY_DIR}" && kustomize edit set image "${IMAGE_REPO}=${IMAGE_REPO}:${IMAGE_TAG}")
else
  if grep -q "images:" "${KUST_FILE}"; then
    sed -i.bak -E "s|newTag:.*|newTag: ${IMAGE_TAG}|" "${KUST_FILE}"
    rm -f "${KUST_FILE}.bak"
  else
    printf "\nimages:\n  - name: %s\n    newTag: %s\n" "${IMAGE_REPO}" "${IMAGE_TAG}" >> "${KUST_FILE}"
  fi
fi

# Validate rendered YAML before prompting to commit
kubectl kustomize "${OVERLAY_DIR}" > /dev/null
echo "[OK] Updated ${KUST_FILE} to ${IMAGE_REPO}:${IMAGE_TAG} and validated Kustomize build."
git diff "${KUST_FILE}" || true
echo ""
echo "Next step to trigger ArgoCD sync:"
echo "  git add ${KUST_FILE}"
echo "  git commit -m \"chore(gitops): promote ${IMAGE_TAG} to ${TARGET_ENV} [skip ci]\""
echo "  git push"



