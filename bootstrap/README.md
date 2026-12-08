# Bootstrap

Argo CD is the one component installed by hand. Everything else is created by Argo CD from this repository.

## 1. Install Argo CD with Helm

```bash
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update argo
helm upgrade --install argocd argo/argo-cd \
  --version 10.20.6 \
  --namespace argocd --create-namespace \
  --values bootstrap/argocd-values.yaml \
  --wait
```

`make argocd` runs the same command (see `scripts/argocd.sh`) and also creates the `grafana-admin` Secret that kube-prometheus-stack expects.

`argocd-values.yaml` adds the health check for `argoproj.io/Application` resources. Without it, sync waves in an app-of-apps do not wait for child Applications to become Healthy.

## 2. Apply the root Application

```bash
kubectl apply -f bootstrap/root-dev.yaml    # or root-prod.yaml
```

The root Application renders the `apps/` chart with `envs/<env>/apps.yaml`. That chart produces one Argo CD Application per component, ordered by sync waves.

If you fork this repository, change `repoURL` in `bootstrap/root-*.yaml` and in `apps/values.yaml` first.

## 3. Log in

```bash
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo
kubectl -n argocd port-forward svc/argocd-server 8080:80
```

Open http://localhost:8080 and log in as `admin`. Delete `argocd-initial-admin-secret` after changing the password.
