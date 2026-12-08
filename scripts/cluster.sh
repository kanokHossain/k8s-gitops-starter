#!/usr/bin/env bash
# Create the local kind cluster (idempotent).
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"
require kind kubectl

if kind get clusters 2>/dev/null | grep -qx "$CLUSTER_NAME"; then
  log "kind cluster '$CLUSTER_NAME' already exists"
else
  log "creating kind cluster '$CLUSTER_NAME'"
  kind create cluster --name "$CLUSTER_NAME" --config "$REPO_ROOT/scripts/kind-config.yaml" --wait 120s
fi
kubectl cluster-info --context "kind-$CLUSTER_NAME"
