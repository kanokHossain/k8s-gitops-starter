{{- define "rag-db.name" -}}
{{- default .Release.Name .Values.clusterName | trunc 50 | trimSuffix "-" }}
{{- end }}

{{- define "rag-db.labels" -}}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | trunc 63 | trimSuffix "-" }}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/component: database
app.kubernetes.io/part-of: rag-starter-kit
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}
