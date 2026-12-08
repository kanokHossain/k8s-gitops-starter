# Local quick start with kind. Run `make help` for the targets.

CLUSTER_NAME         ?= gitops-starter
ENV                  ?= dev
ARGOCD_CHART_VERSION ?= 10.20.6
RAG_SRC              ?= ../rag-starter-kit
IMAGE                ?= ghcr.io/kanokhossain/rag-starter-kit
TAG                  ?= 0.1.0

export CLUSTER_NAME ENV ARGOCD_CHART_VERSION RAG_SRC IMAGE TAG

CHARTS := charts/rag-app charts/rag-db apps

.DEFAULT_GOAL := help

.PHONY: help
help: ## Show this help
	@awk 'BEGIN {FS = ":.*## "} /^[a-zA-Z_-]+:.*## / {printf "  %-14s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

.PHONY: cluster
cluster: ## Create the kind cluster
	@scripts/cluster.sh

.PHONY: image
image: ## Build rag-starter-kit from RAG_SRC and load it into kind
	@scripts/image.sh

.PHONY: argocd
argocd: ## Install Argo CD with Helm and create the Grafana admin Secret
	@scripts/argocd.sh

.PHONY: bootstrap
bootstrap: ## Apply the root Application for ENV (default: dev)
	@scripts/bootstrap.sh

.PHONY: up
up: cluster image argocd bootstrap ## cluster + image + argocd + bootstrap

.PHONY: status
status: ## Show Argo CD Applications and rag pods
	@kubectl -n argocd get applications
	@kubectl -n rag get cluster,pods 2>/dev/null || true

.PHONY: port-forward
port-forward: ## Forward Argo CD, Grafana, Prometheus and rag-app to localhost
	@scripts/port-forward.sh

.PHONY: down
down: ## Delete the kind cluster
	@scripts/down.sh

.PHONY: lint
lint: ## helm lint + yamllint (same checks as CI, minus kubeconform)
	@for c in $(CHARTS); do helm lint $$c || exit 1; done
	@helm lint charts/rag-app -f envs/dev/rag-app.yaml
	@helm lint charts/rag-app -f envs/prod/rag-app.yaml
	@yamllint .

.PHONY: template
template: ## Render all charts for ENV into rendered/ENV
	@mkdir -p rendered/$(ENV)
	helm template root apps -f envs/$(ENV)/apps.yaml > rendered/$(ENV)/apps.yaml
	helm template rag-db charts/rag-db -n rag -f envs/$(ENV)/rag-db.yaml > rendered/$(ENV)/rag-db.yaml
	helm template rag-app charts/rag-app -n rag -f envs/$(ENV)/rag-app.yaml > rendered/$(ENV)/rag-app.yaml
	@echo "rendered into rendered/$(ENV)/"

.PHONY: check
check: ## Render dev and prod, then run the policy checks used in CI
	@$(MAKE) --no-print-directory template ENV=dev
	@$(MAKE) --no-print-directory template ENV=prod
	@python3 scripts/check-rendered.py rendered
