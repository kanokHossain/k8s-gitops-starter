#!/usr/bin/env bash
# Install or upgrade Argo CD with Helm, and create the Grafana admin Secret.
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"
require helm kubectl

log "installing Argo CD chart $ARGOCD_CHART_VERSION"
helm repo add argo https://argoproj.github.io/argo-helm >/dev/null 2>&1 || true
helm repo update argo >/dev/null
helm upgrade --install argocd argo/argo-cd \
  --version "$ARGOCD_CHART_VERSION" \
  --namespace argocd --create-namespace \
  --values "$REPO_ROOT/bootstrap/argocd-values.yaml" \
  --wait --timeout 10m

# kube-prometheus-stack reads the Grafana admin credentials from this Secret (grafana.admin.existingSecret).
kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f - >/dev/null
if kubectl -n monitoring get secret grafana-admin >/dev/null 2>&1; then
  log "secret monitoring/grafana-admin already exists"
else
  log "creating secret monitoring/grafana-admin with a random password"
  password="$(LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 24 || true)"
  kubectl -n monitoring create secret generic grafana-admin \
    --from-literal=admin-user=admin \
    --from-literal=admin-password="$password" >/dev/null
fi

log "Argo CD is ready. Next: make bootstrap"
