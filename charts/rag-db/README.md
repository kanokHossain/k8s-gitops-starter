# rag-db

![Version: 0.1.0](https://img.shields.io/badge/Version-0.1.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square)

A CloudNativePG `Cluster` for rag-app. Requires the [CloudNativePG](https://cloudnative-pg.io) operator and its CRDs.

## pgvector

The app runs `CREATE EXTENSION IF NOT EXISTS vector` on startup, but the `app` user is not a superuser, so the extension is created at bootstrap instead, through `bootstrap.initdb.postInitApplicationSQL`. That SQL runs as the `postgres` superuser inside the application database.

The extension files must be present in the image. CloudNativePG publishes `minimal` images (no pgvector) and `standard` images (with pgvector). The operator's built-in default is a deprecated `system` image, so this chart pins a `standard` image explicitly: `ghcr.io/cloudnative-pg/postgresql:18.7-standard-trixie`. If you switch to a `minimal` image, bootstrap fails with `extension "vector" is not available`.

## What the operator creates

For a Cluster named `rag-db`: Services `rag-db-rw`, `rag-db-ro`, `rag-db-r`; Secret `rag-db-app` with `username`, `password`, `host`, `port`, `dbname`, `uri` and related keys; TLS certificates; and, when `enablePDB` is true, PodDisruptionBudgets.

## Values

Table format follows [helm-docs](https://github.com/norwoodj/helm-docs).

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| clusterName | string | `""` | Cluster name. Defaults to the release name. CloudNativePG derives `<name>-rw` (Service) and `<name>-app` (Secret) from it. |
| instances | int | `1` | Number of PostgreSQL instances: one primary plus `instances - 1` streaming replicas. |
| imageName | string | `"ghcr.io/cloudnative-pg/postgresql:18.7-standard-trixie"` | PostgreSQL image. CloudNativePG `standard` images include pgvector; `minimal` images do not. |
| primaryUpdateStrategy | string | `"unsupervised"` | `unsupervised` lets the operator switch over and restart the primary during updates; `supervised` waits for you. |
| enablePDB | bool | `false` | Create the operator-managed PodDisruptionBudgets. Turn off for single-instance clusters so node drains are not blocked. |
| bootstrap.database | string | `"app"` | Application database created by initdb. |
| bootstrap.owner | string | `"app"` | Owner of the application database. CloudNativePG stores its credentials in `<name>-app`. |
| bootstrap.postInitApplicationSQL | list | `["CREATE EXTENSION IF NOT EXISTS vector;"]` | SQL run as superuser in the application database after initdb. pgvector must be created here because the app user is not a superuser. |
| storage.size | string | `"1Gi"` | PVC size for PGDATA. |
| storage.storageClass | string | `""` | StorageClass. Empty uses the cluster default. |
| walStorage.enabled | bool | `false` | Put WAL on its own volume. |
| walStorage.size | string | `"1Gi"` | PVC size for WAL. |
| walStorage.storageClass | string | `""` | StorageClass for WAL. Empty uses the cluster default. |
| resources | object | `{"requests":{"cpu":"100m","memory":"256Mi"},"limits":{"memory":"512Mi"}}` | Resources for each PostgreSQL pod. |
| parameters | object | `{"max_connections":"100","shared_buffers":"128MB"}` | PostgreSQL configuration parameters (`postgresql.conf`). |
| affinity.enablePodAntiAffinity | bool | `true` | Spread instances with pod anti-affinity. |
| affinity.topologyKey | string | `"kubernetes.io/hostname"` | Topology key for anti-affinity. |
| affinity.podAntiAffinityType | string | `"preferred"` | `preferred` or `required`. |
| podMonitor.enabled | bool | `false` | Create a PodMonitor for the instance metrics endpoint (port 9187). Requires the Prometheus Operator CRDs. |
| podMonitor.labels | object | `{}` | Extra labels for the PodMonitor. |
