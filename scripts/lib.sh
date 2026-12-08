#!/usr/bin/env bash
# Shared helpers for the scripts in this directory.
set -euo pipefail

log() { printf '==> %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

require() {
  for cmd in "$@"; do
    command -v "$cmd" >/dev/null 2>&1 || die "'$cmd' is required but not installed"
  done
}

CLUSTER_NAME="${CLUSTER_NAME:-gitops-starter}"
ENV="${ENV:-dev}"
ARGOCD_CHART_VERSION="${ARGOCD_CHART_VERSION:-10.20.6}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export CLUSTER_NAME ENV ARGOCD_CHART_VERSION REPO_ROOT
