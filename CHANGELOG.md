# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [0.1.0] - 2026-12-09

### Added

- `charts/rag-app`: Helm chart for rag-starter-kit with probes, resource defaults, non-root and
  read-only root filesystem security context, topology spread, Service, optional Ingress, HPA,
  PodDisruptionBudget, ServiceMonitor and Grafana dashboard, `existingSecret` support for the
  model API key and database password, `values.schema.json` and NOTES.
- `charts/rag-db`: CloudNativePG `Cluster` on a `standard` PostgreSQL 18 image, with the
  `vector` extension created at bootstrap and an optional PodMonitor.
- `apps/`: app-of-apps chart rendering Argo CD Applications for kube-prometheus-stack 94.6.0,
  ingress-nginx 4.15.1, cert-manager v1.21.3 (optional), CloudNativePG 0.29.2 (operator 1.30.2),
  rag-db and rag-app, ordered with sync waves, with automated prune and self-heal.
- `bootstrap/`: Argo CD Helm values (chart 10.20.6) including the Application health check that
  sync waves rely on, and root Applications for `dev` and `prod`.
- `envs/dev` and `envs/prod` values: single replica and single database instance for dev;
  autoscaling, PodDisruptionBudgets, three database instances and persistent monitoring for prod.
- Grafana dashboard for rag-app: replicas, CPU, memory, restarts, throttling, and HTTP rate,
  errors and latency as measured by ingress-nginx.
- `Makefile` and `scripts/` for a local kind quick start.
- GitHub Actions CI: yamllint, shellcheck, helm lint, helm template for dev and prod, policy
  checks on the rendered output, and kubeconform with CRD schemas from the datree CRDs-catalog.

[0.1.0]: https://github.com/kanokHossain/k8s-gitops-starter/releases/tag/v0.1.0
