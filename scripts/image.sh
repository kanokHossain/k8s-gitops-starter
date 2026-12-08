#!/usr/bin/env bash
# Build the rag-starter-kit image from a local checkout and load it into the kind cluster.
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"
require docker kind

RAG_SRC="${RAG_SRC:-$REPO_ROOT/../rag-starter-kit}"
IMAGE="${IMAGE:-ghcr.io/kanokhossain/rag-starter-kit}"
TAG="${TAG:-0.1.0}"

[[ -f "$RAG_SRC/Dockerfile" ]] || die "no Dockerfile in RAG_SRC=$RAG_SRC (clone rag-starter-kit there or set RAG_SRC)"

log "building $IMAGE:$TAG from $RAG_SRC"
docker build -t "$IMAGE:$TAG" "$RAG_SRC"
log "loading $IMAGE:$TAG into kind cluster '$CLUSTER_NAME'"
kind load docker-image "$IMAGE:$TAG" --name "$CLUSTER_NAME"
