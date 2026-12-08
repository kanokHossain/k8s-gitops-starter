#!/usr/bin/env bash
# Forward Argo CD, Grafana, Prometheus and rag-app to localhost. Ctrl-C stops all of them.
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"
require kubectl

pids=()
cleanup() { kill "${pids[@]}" 2>/dev/null || true; }
trap cleanup EXIT INT TERM

forward() {
  local ns="$1" target="$2" ports="$3" label="$4"
  if kubectl -n "$ns" get "$target" >/dev/null 2>&1; then
    kubectl -n "$ns" port-forward "$target" "$ports" >/dev/null 2>&1 &
    pids+=("$!")
    printf '  %-11s http://localhost:%s\n' "$label" "${ports%%:*}"
  else
    printf '  %-11s skipped (%s/%s not found yet)\n' "$label" "$ns" "$target"
  fi
}

echo "Port-forwards:"
forward argocd     svc/argocd-server                     8080:80   "Argo CD"
forward monitoring svc/kube-prometheus-stack-grafana     3000:80   "Grafana"
forward monitoring svc/kube-prometheus-stack-prometheus  9090:9090 "Prometheus"
forward rag        svc/rag-app                           8000:80   "rag-app"

cat <<'MSG'

Credentials:
  Argo CD  admin / kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d
  Grafana  admin / kubectl -n monitoring get secret grafana-admin -o jsonpath='{.data.admin-password}' | base64 -d

Press Ctrl-C to stop.
MSG
wait
