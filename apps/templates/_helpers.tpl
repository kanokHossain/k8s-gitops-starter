{{/*
Common metadata for a child Application.
Usage: include "apps.metadata" (dict "root" $ "name" "rag-app" "wave" .syncWave)
*/}}
{{- define "apps.metadata" -}}
name: {{ .name }}
namespace: {{ .root.Values.argocdNamespace }}
labels:
  app.kubernetes.io/part-of: k8s-gitops-starter
  app.kubernetes.io/managed-by: argocd
  k8s-gitops-starter/env: {{ .root.Values.env }}
annotations:
  argocd.argoproj.io/sync-wave: {{ .wave | quote }}
finalizers:
  - resources-finalizer.argocd.argoproj.io
{{- end }}

{{/*
Sync policy with optional extra syncOptions.
Usage: include "apps.syncPolicy" (dict "root" $ "options" (list "ServerSideApply=true"))
*/}}
{{- define "apps.syncPolicy" -}}
{{- toYaml .root.Values.syncPolicy }}
syncOptions:
  - CreateNamespace=true
  {{- range .options }}
  - {{ . }}
  {{- end }}
{{- end }}

{{/*
Source for an upstream Helm chart.
Usage: include "apps.chartSource" (dict "name" "ingress-nginx" "component" .Values.ingressNginx)
*/}}
{{- define "apps.chartSource" -}}
repoURL: {{ .component.repoURL }}
chart: {{ .component.chart }}
targetRevision: {{ .component.version | quote }}
helm:
  releaseName: {{ .name }}
  {{- with .component.values }}
  valuesObject:
    {{- toYaml . | nindent 4 }}
  {{- end }}
{{- end }}
