# k8s-gitops-starter

[![CI](https://github.com/kanokHossain/k8s-gitops-starter/actions/workflows/ci.yml/badge.svg)](https://github.com/kanokHossain/k8s-gitops-starter/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

A GitOps starter that takes a Kubernetes cluster from empty to a running application with a highly available Postgres database and monitoring. Argo CD installs everything from this repository using the app-of-apps pattern: an ingress controller, the CloudNativePG operator, kube-prometheus-stack, optionally cert-manager, a pgvector-enabled Postgres cluster, and [rag-starter-kit](https://github.com/kanokHossain/rag-starter-kit), a FastAPI retrieval-augmented generation service. Components are ordered with sync waves, every chart version is pinned, and `dev` and `prod` differ only in values files. A local kind cluster runs the whole stack with five `make` targets.

## Architecture

```mermaid
flowchart LR
  dev[Engineer] -->|pull request, review, merge| git[(Git: k8s-gitops-starter)]

  subgraph cluster[Kubernetes cluster]
    argo[Argo CD] -->|root Application| root[apps/ chart + envs/ENV/apps.yaml]
    root -->|wave 0| kps[kube-prometheus-stack]
    root -->|wave 1| ing[ingress-nginx]
    root -->|wave 1| cnpg[CloudNativePG operator]
    root -->|wave 1, optional| cm[cert-manager]
    root -->|wave 2| db[rag-db: CNPG Cluster + pgvector]
    root -->|wave 3| app[rag-app: FastAPI]

    user[Client] --> ing
    ing --> app
    app -->|SQL, TLS| db
    cnpg -->|manages| db
    kps -.->|scrapes| ing
    kps -.->|scrapes| db
    kps -.->|scrapes| app
  end

  argo -->|polls| git
```

The root Application waits for each wave to be Healthy before starting the next:

| Wave | Applications | Why this order |
|------|--------------|----------------|
| 0 | kube-prometheus-stack | Installs the `ServiceMonitor` and `PodMonitor` CRDs that later components create. |
| 1 | ingress-nginx, cloudnative-pg, cert-manager (optional) | Platform controllers and their CRDs. |
| 2 | rag-db | Needs the CloudNativePG `Cluster` CRD and a running operator. |
| 3 | rag-app | Needs the database Service and the `rag-db-app` Secret the operator generates. |

## What you get

- **`charts/rag-app`**: a Helm chart for the application. Startup, readiness and liveness probes; resource defaults; non-root user, read-only root filesystem, dropped capabilities and `RuntimeDefault` seccomp; topology spread across zones and nodes; Service, optional Ingress, HorizontalPodAutoscaler, PodDisruptionBudget and ServiceAccount; a ConfigMap for non-secret settings; `existingSecret` references for the database password and model API key; optional ServiceMonitor; `values.schema.json`, `NOTES.txt` and a [values reference](charts/rag-app/README.md).
- **`charts/rag-db`**: a CloudNativePG `Cluster` that creates the `vector` extension at bootstrap, on an image that actually ships pgvector (see [Database](#database)).
- **`apps/`**: the app-of-apps chart. One Argo CD Application per component, with sync waves, automated sync with prune and self-heal, retries, and pinned chart versions.
- **`envs/dev` and `envs/prod`**: dev is one app replica and one database instance; prod runs 3 to 10 app replicas behind an HPA and PDB, a three-instance database with required anti-affinity and a separate WAL volume, two Prometheus replicas with persistent storage, and an autoscaled ingress controller.
- **A Grafana dashboard** for rag-app, shipped as a ConfigMap.
- **A local quick start** on kind: `make cluster`, `make argocd`, `make bootstrap`, `make port-forward`, `make down`.
- **CI** that lints, renders both environments, runs policy checks on the output, and validates every manifest, including Argo CD, CloudNativePG and Prometheus Operator resources, against its schema.

### Pinned versions

| Component | Chart | Version | App version |
|-----------|-------|---------|-------------|
| Argo CD | `argo/argo-cd` | 10.20.6 | v3.6.4 |
| kube-prometheus-stack | `prometheus-community/kube-prometheus-stack` | 94.6.0 | Prometheus Operator v0.95.2 |
| ingress-nginx | `ingress-nginx/ingress-nginx` | 4.15.1 | 1.15.1 |
| CloudNativePG | `cnpg/cloudnative-pg` | 0.29.2 | 1.30.2 |
| cert-manager | `jetstack/cert-manager` | v1.21.3 | v1.21.3 |
| PostgreSQL | CNPG image `18.7-standard-trixie` | | 18.7 with pgvector |

Versions were current stable releases in December 2026. They live in `apps/values.yaml` (and `ARGOCD_CHART_VERSION` in the `Makefile`); see [Upgrading](#upgrading).

> **ingress-nginx is retired.** The Kubernetes project ended best-effort maintenance of ingress-nginx in March 2026: existing charts and images stay available, but there are no further releases or security fixes. 4.15.1 is the last chart on its main branch. It is used here because it is still the most familiar Ingress controller and keeps the starter simple. For a long-lived cluster, plan the move to a Gateway API implementation (see [Roadmap](#roadmap)); only the `ingressNginx` entry in `apps/` and the `ingress` block in the rag-app values need to change.

## Prerequisites

For the local quick start:

- Docker with at least 4 CPUs and 8 GB of memory available to it
- [kind](https://kind.sigs.k8s.io/) 0.30 or later
- kubectl 1.31 or later
- Helm 3.15 or later (Helm 4 works)
- make, bash, git
- A checkout of [rag-starter-kit](https://github.com/kanokHossain/rag-starter-kit) next to this repository, to build the application image

For a real cluster: Kubernetes 1.29 or later (CloudNativePG 1.30 requires it), a default StorageClass, and a way to expose a `LoadBalancer` Service.

## Local quick start with kind

```bash
git clone https://github.com/kanokHossain/k8s-gitops-starter.git
git clone https://github.com/kanokHossain/rag-starter-kit.git
cd k8s-gitops-starter

make cluster        # kind cluster "gitops-starter"; host ports 8088/8443 reach the ingress controller
make image          # docker build ../rag-starter-kit, then kind load docker-image
make argocd         # Helm-install Argo CD and create the Grafana admin Secret
make bootstrap      # kubectl apply -f bootstrap/root-dev.yaml
make status         # Argo CD Applications, the database Cluster and the rag pods
```

`make up` runs `cluster`, `image`, `argocd` and `bootstrap` in sequence.

The first sync takes several minutes: kube-prometheus-stack is large, and the database must initialise before rag-app starts. Watch it with:

```bash
kubectl -n argocd get applications -w
```

When all six Applications (`root`, `kube-prometheus-stack`, `ingress-nginx`, `cloudnative-pg`, `rag-db`, `rag-app`) show `Synced` and `Healthy`:

```bash
# Through the ingress controller (localtest.me resolves to 127.0.0.1)
curl http://rag.localtest.me:8088/health

# Add a document and ask a question
curl -X POST http://rag.localtest.me:8088/documents \
  -H 'Content-Type: application/json' \
  -d '{"source": "notes.md", "text": "Argo CD syncs this cluster from Git."}'
curl -X POST http://rag.localtest.me:8088/ask \
  -H 'Content-Type: application/json' \
  -d '{"question": "What syncs this cluster?"}'
```

If your DNS resolver refuses names that resolve to 127.0.0.1, use `curl -H 'Host: rag.localtest.me' http://127.0.0.1:8088/health`.

Open the UIs:

```bash
make port-forward
```

| UI | URL | User | Password |
|----|-----|------|----------|
| Argo CD | http://localhost:8080 | `admin` | `kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' \| base64 -d` |
| Grafana | http://localhost:3000 | `admin` | `kubectl -n monitoring get secret grafana-admin -o jsonpath='{.data.admin-password}' \| base64 -d` |
| Prometheus | http://localhost:9090 | | |
| rag-app | http://localhost:8000/health | | |

Tear everything down:

```bash
make down
```

Useful variables: `CLUSTER_NAME` (default `gitops-starter`), `ENV` (`dev`), `RAG_SRC` (`../rag-starter-kit`), `IMAGE` (`ghcr.io/kanokhossain/rag-starter-kit`), `TAG` (`0.1.0`), `ARGOCD_CHART_VERSION` (`10.20.6`). For example: `make image RAG_SRC=~/src/rag-starter-kit`.

### About the application image

No public rag-starter-kit image is published yet. The charts default to `ghcr.io/kanokhossain/rag-starter-kit:0.1.0` with `imagePullPolicy: IfNotPresent`, so on kind the image built and loaded by `make image` is used without contacting a registry. The equivalent manual steps are:

```bash
docker build -t ghcr.io/kanokhossain/rag-starter-kit:0.1.0 ../rag-starter-kit
kind load docker-image ghcr.io/kanokhossain/rag-starter-kit:0.1.0 --name gitops-starter
```

If you skip this step, rag-app pods stay in `ErrImagePull`; everything else still deploys.

### Local changes need a push

Argo CD reads from Git, not from your working tree. The root Applications point at `https://github.com/kanokHossain/k8s-gitops-starter.git`. To experiment with your own changes, fork the repository and update `repoURL` in `apps/values.yaml`, `bootstrap/root-dev.yaml` and `bootstrap/root-prod.yaml`, then push. `make template` renders everything locally if you only want to inspect the output.

## Deploying to a real cluster

1. **Fork and point at your fork.** Change `repoURL` in `apps/values.yaml` and `bootstrap/root-prod.yaml`. Set `targetRevision` in `bootstrap/root-prod.yaml` and `envs/prod/apps.yaml` to a tag or commit rather than `main`.
2. **Publish the application image.** Push rag-starter-kit to a registry your cluster can pull from and set `image.repository` and `image.tag` in `envs/prod/rag-app.yaml`. For a private registry, add `imagePullSecrets`.
3. **Set the hostname.** Replace `rag.example.com` in `envs/prod/rag-app.yaml`.
4. **Install Argo CD** with the same chart and values as locally:

   ```bash
   helm repo add argo https://argoproj.github.io/argo-helm
   helm upgrade --install argocd argo/argo-cd --version 10.20.6 \
     --namespace argocd --create-namespace \
     --values bootstrap/argocd-values.yaml --wait
   ```

   `bootstrap/argocd-values.yaml` sets `server.insecure: true` because TLS is expected to terminate in front of Argo CD. Expose it through an Ingress with TLS, or keep it private and use `kubectl port-forward`. Configure SSO before giving others access.
5. **Create the Secrets the manifests reference** (or have External Secrets create them, see [Secrets](#secrets)):

   ```bash
   kubectl create namespace monitoring
   kubectl -n monitoring create secret generic grafana-admin \
     --from-literal=admin-user=admin --from-literal=admin-password='<strong password>'

   kubectl create namespace rag
   kubectl -n rag create secret generic rag-app-model --from-literal=api-key='<model API key>'
   ```

6. **Apply the root Application:**

   ```bash
   kubectl apply -f bootstrap/root-prod.yaml
   ```

7. **Create a ClusterIssuer** once cert-manager is Healthy. The prod Ingress asks for `letsencrypt-prod`:

   ```yaml
   apiVersion: cert-manager.io/v1
   kind: ClusterIssuer
   metadata:
     name: letsencrypt-prod
   spec:
     acme:
       server: https://acme-v02.api.letsencrypt.org/directory
       email: you@example.com
       privateKeySecretRef:
         name: letsencrypt-prod
       solvers:
         - http01:
             ingress:
               ingressClassName: nginx
   ```

   Commit it to your fork (for example as another Application or under a platform chart) once you settle on an issuer.

8. **Point DNS** for your hostname at the ingress controller's load balancer:

   ```bash
   kubectl -n ingress-nginx get svc ingress-nginx-controller
   ```

The prod database uses `podAntiAffinityType: required`, so it needs at least three schedulable nodes. Prometheus, Alertmanager, Grafana and Postgres all create PersistentVolumeClaims against the default StorageClass.

### Amazon EKS

- Install the Amazon EBS CSI driver add-on and make a `gp3` StorageClass the default, or set `storage.storageClass` in `envs/prod/rag-db.yaml` and the Prometheus `storageSpec`.
- For a Network Load Balancer, install the AWS Load Balancer Controller and uncomment the Service annotations in `envs/prod/apps.yaml`.
- Spread worker nodes over at least three Availability Zones so the topology spread and database anti-affinity have room to work.
- Give the rag-app ServiceAccount an IAM role through `serviceAccount.annotations` (IRSA) only if the app needs AWS APIs; it does not today.

This repository pairs with [terraform-aws-saas-baseline](https://github.com/kanokHossain/terraform-aws-saas-baseline) by the same author. That repository runs the same rag-starter-kit service on Amazon ECS with RDS; this one is the Kubernetes path. Its network module (a VPC with public and private subnets across Availability Zones) is a suitable base for an EKS cluster, which you create separately before following the steps above.

## Repository layout

```text
.
├── apps/                      # App-of-apps Helm chart: one Argo CD Application per component
│   ├── Chart.yaml
│   ├── values.yaml            # repoURL, sync policy, sync waves, pinned chart versions, shared values
│   └── templates/             # kube-prometheus-stack, ingress-nginx, cert-manager, cloudnative-pg, rag-db, rag-app
├── bootstrap/
│   ├── README.md              # Argo CD installation steps
│   ├── argocd-values.yaml     # Argo CD Helm values (incl. Application health check)
│   ├── root-dev.yaml          # Root Application for dev
│   └── root-prod.yaml         # Root Application for prod
├── charts/
│   ├── rag-app/               # Application chart (values.schema.json, NOTES.txt, dashboard, ci/ values)
│   └── rag-db/                # CloudNativePG Cluster chart
├── envs/
│   ├── dev/                   # apps.yaml, rag-app.yaml, rag-db.yaml for kind
│   └── prod/                  # apps.yaml, rag-app.yaml, rag-db.yaml for a production cluster
├── scripts/                   # kind config and the scripts behind the make targets
├── .github/workflows/ci.yml   # yamllint, shellcheck, helm lint/template, policy checks, kubeconform
├── Makefile
├── CHANGELOG.md
└── LICENSE
```

## How the GitOps flow works

1. **Change values in Git.** For example, raise `autoscaling.maxReplicas` in `envs/prod/rag-app.yaml`, bump a chart version in `apps/values.yaml`, or ship a new image tag.
2. **Open a pull request.** CI lints the charts, renders `dev` and `prod`, runs policy checks (pinned chart versions, sync waves, no password in the database URL, pgvector at bootstrap, PDB/HPA only where expected) and validates every manifest with kubeconform. Reviewers see the exact values diff.
3. **Merge.** Nothing is applied by CI; the cluster pulls.
4. **Argo CD syncs.** Argo CD polls the repository (every three minutes by default), re-renders the affected Applications and applies the difference. `selfHeal` reverts manual edits in the cluster; `prune` deletes resources removed from Git. Rolling back is `git revert`.

The root Application only renders other Applications, so adding a component is one template in `apps/templates/` plus its values.

## Database

rag-starter-kit runs `CREATE EXTENSION IF NOT EXISTS vector` on startup, but CloudNativePG creates the application database owned by a non-superuser (`app`), and pgvector requires a superuser to create. The extension is therefore created during bootstrap, in `charts/rag-db`:

```yaml
bootstrap:
  initdb:
    database: app
    owner: app
    postInitApplicationSQL:
      - CREATE EXTENSION IF NOT EXISTS vector;
```

`postInitApplicationSQL` runs as `postgres` inside the `app` database. Afterwards the app's own `CREATE EXTENSION IF NOT EXISTS` is a no-op.

The extension must also exist in the image. CloudNativePG publishes three image types: `minimal` (no pgvector), `standard` (adds pgvector, PGAudit, failover slots, all locales) and the deprecated `system`. The operator's built-in default in 1.30 is a `system` image, so `charts/rag-db` pins a `standard` image explicitly: `ghcr.io/cloudnative-pg/postgresql:18.7-standard-trixie`. CI fails if the image is not a `standard` one.

The app connects as `app` to the `rag-db-rw` Service. The ConfigMap holds a URL without a password, `postgresql://app@rag-db-rw:5432/app?sslmode=require`, and the password reaches the container as `PGPASSWORD` from the `rag-db-app` Secret that CloudNativePG generates. libpq, which psycopg uses, reads `PGPASSWORD` when the URL has no password.

## Secrets

The charts never create Secrets and never put secret values in Git. They reference Secrets by name:

| Secret | Namespace | Keys | Created by |
|--------|-----------|------|------------|
| `rag-db-app` | `rag` | `username`, `password`, `uri`, ... | CloudNativePG, automatically |
| `rag-app-model` (prod) | `rag` | `api-key` | You, before syncing prod |
| `grafana-admin` | `monitoring` | `admin-user`, `admin-password` | `make argocd` locally; you in prod |

The Grafana password is an `existingSecret` on purpose: if the Grafana chart generates a random password, Argo CD renders a different one on every refresh and the Application never settles.

Creating Secrets by hand is fine for a starter, but it is the gap to close first. The usual next steps:

- [External Secrets Operator](https://external-secrets.io/) to sync from AWS Secrets Manager, Vault or similar. Add it as another Application in wave 1 and replace the manual `kubectl create secret` steps with `ExternalSecret` resources in Git.
- [Sealed Secrets](https://github.com/bitnami-labs/sealed-secrets) to commit encrypted Secrets that only the cluster can decrypt.

Either way, the charts do not change: they still reference `existingSecret` names.

## Observability

kube-prometheus-stack installs Prometheus, Grafana, Alertmanager (prod only), kube-state-metrics and node-exporter, with its default dashboards and alerts. Prometheus is configured to select ServiceMonitors and PodMonitors from every namespace, so the following are scraped without extra labels:

- ingress-nginx controller metrics (ServiceMonitor from the ingress-nginx chart)
- CloudNativePG operator (PodMonitor) and each Postgres instance (PodMonitor from `charts/rag-db`)
- cert-manager, when enabled

The **rag-app / Overview** dashboard is provisioned from `charts/rag-app/dashboards/rag-app.json` through the Grafana sidecar. What it shows, and where the data comes from:

| Panel | Source |
|-------|--------|
| Available and desired replicas, pods not ready | kube-state-metrics |
| CPU, memory, CPU throttling | cAdvisor (kubelet) |
| Container restarts | kube-state-metrics |
| Request rate by status, 5xx ratio, p50/p95/p99 latency | ingress-nginx controller metrics |

**rag-starter-kit does not expose application metrics today.** It has no `/metrics` endpoint, so there are no in-process request counters, latency histograms, retrieval scores or model-call timings. The HTTP panels are measured at the ingress controller: they cover only traffic that goes through the Ingress (not port-forwards or in-cluster calls), and latency includes the time between the controller and the pod. The chart's `serviceMonitor` option exists for when the app adds a metrics endpoint; it is off by default and should stay off until then, or Prometheus will report the target as down.

Postgres metrics from the CloudNativePG exporter are collected; this repository does not ship a dashboard for them. The CloudNativePG project publishes one that can be imported into Grafana.

## Upgrading

- **Platform charts.** Change `version` for the component in `apps/values.yaml`, read the upstream release notes (kube-prometheus-stack major versions often require CRD or values changes), open a pull request, merge. Argo CD performs the upgrade. Try it in `dev` first by pointing the dev root Application at the branch.
- **Argo CD.** Bump `ARGOCD_CHART_VERSION` in the `Makefile` and `scripts/lib.sh` (and the version in `bootstrap/README.md`), then run `make argocd`. Argo CD is installed by Helm, not by itself; see [Roadmap](#roadmap).
- **Application.** Change `image.tag` in `envs/<env>/rag-app.yaml`. The Deployment rolls with `maxUnavailable: 0`, gated by the readiness probe. In prod the PDB keeps at least `replicas - 1` pods during voluntary disruptions.
- **PostgreSQL minor versions.** Change `imageName` in `charts/rag-db/values.yaml`. CloudNativePG restarts replicas first, then switches over the primary (`primaryUpdateStrategy: unsupervised`).
- **PostgreSQL major versions** and **CloudNativePG operator upgrades** need more care; follow the CloudNativePG documentation for the versions involved and take a backup first.

## Troubleshooting

| Symptom | Likely cause and fix |
|---------|----------------------|
| `rag-app` pods in `ErrImagePull` / `ImagePullBackOff` | The image is not in the kind node. Run `make image`, and check that `TAG` matches `image.tag` in `envs/dev/rag-app.yaml`. |
| `rag-app` pods in `CreateContainerConfigError` | A referenced Secret is missing: `rag-db-app` (database not initialised yet; check `kubectl -n rag get cluster`) or, in prod, `rag-app-model`. |
| `root` stays `Progressing` | A child Application is not Healthy yet. `kubectl -n argocd get applications`, then `kubectl -n argocd describe application <name>`. If waves never advance, confirm the Application health check from `bootstrap/argocd-values.yaml` is in the `argocd-cm` ConfigMap. |
| `metadata.annotations: Too long` during sync | Large CRDs applied client-side. The Applications that ship big CRDs already use `ServerSideApply=true`; add it to any new one. |
| `rag-db` stuck with `extension "vector" is not available` | The Cluster uses an image without pgvector (for example a `minimal` image). Use a `standard` image. |
| A rag-app pod restarts once on first deploy with several replicas | Replicas create the tables concurrently on first start and one can lose the race. The restarted pod finds the tables and starts normally. |
| Grafana login fails | The password is in `monitoring/grafana-admin`. If you recreated the Secret, restart Grafana: `kubectl -n monitoring rollout restart deployment kube-prometheus-stack-grafana`. |
| `make cluster` fails with "port is already allocated" | Something else uses host port 8088 or 8443. Change `hostPort` in `scripts/kind-config.yaml`. |
| Pods `Pending` on kind | Docker has too little CPU or memory. Give it at least 4 CPUs and 8 GB. |

## Roadmap

- Replace ingress-nginx with a Gateway API implementation and `HTTPRoute`s.
- Add a Prometheus `/metrics` endpoint to rag-starter-kit, enable the ServiceMonitor, and add application panels (request latency per route, retrieval hit rate, model latency and errors).
- Scheduled backups and point-in-time recovery for the database with the CloudNativePG Barman Cloud plugin and object storage.
- External Secrets Operator as a wave-1 Application, replacing manually created Secrets.
- Argo CD managing its own installation, and an `AppProject` restricting sources, destinations and cluster-scoped resources instead of `default`.
- `ApplicationSet` to drive several clusters or environments from one definition.
- NetworkPolicies between ingress, application and database.
- A published, signed application image and automated version bumps for charts and images.

## License

[MIT](LICENSE) © 2026 Kanok Hossain
