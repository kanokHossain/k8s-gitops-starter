#!/usr/bin/env bash
# Apply the root Application for $ENV. From here on Argo CD reconciles everything from Git.
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"
require kubectl

root="$REPO_ROOT/bootstrap/root-$ENV.yaml"
[[ -f "$root" ]] || die "no root Application for ENV=$ENV ($root)"

log "applying $root"
kubectl apply -f "$root"

cat <<MSG

Argo CD now syncs, in waves:
  0  kube-prometheus-stack
  1  ingress-nginx, cloudnative-pg (and cert-manager when enabled)
  2  rag-db
  3  rag-app

Watch progress:
  kubectl -n argocd get applications -w
MSG
