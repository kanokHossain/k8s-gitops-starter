{{/*
Chart name, truncated to the 63-character DNS label limit.
*/}}
{{- define "rag-app.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Fully qualified name. If the release name already contains the chart name it is used as is.
*/}}
{{- define "rag-app.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{- define "rag-app.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "rag-app.selectorLabels" -}}
app.kubernetes.io/name: {{ include "rag-app.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "rag-app.labels" -}}
helm.sh/chart: {{ include "rag-app.chart" . }}
{{ include "rag-app.selectorLabels" . }}
app.kubernetes.io/version: {{ include "rag-app.imageTag" . | quote }}
app.kubernetes.io/component: api
app.kubernetes.io/part-of: rag-starter-kit
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{- define "rag-app.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "rag-app.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{- define "rag-app.imageTag" -}}
{{- default .Chart.AppVersion .Values.image.tag }}
{{- end }}

{{/*
Database URL without the password. libpq reads the password from PGPASSWORD.
*/}}
{{- define "rag-app.databaseUrl" -}}
{{- with .Values.database }}
{{- printf "postgresql://%s@%s:%d/%s?sslmode=%s" .user .host (int .port) .name .sslMode }}
{{- end }}
{{- end }}
