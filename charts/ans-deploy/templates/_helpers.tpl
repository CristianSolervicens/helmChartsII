{{/*
Expand the name of the chart.
*/}}
{{- define "mychart.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "mychart.fullname" -}}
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

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "mychart.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "mychart.labels" -}}
helm.sh/chart: {{ include "mychart.chart" . }}
{{ include "mychart.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "mychart.selectorLabels" -}}
app.kubernetes.io/name: {{ include "mychart.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "mychart.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "mychart.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}
{{/*
PRO-324. imagePolicy.rejectMutableTags (opt-in, default false).
Rechaza el render si la imagen usa un tag mutable o inválido.
Escape por item: allowMutableTag: true.
*/}}
{{- define "ans-deploy.rejectMutableTag" -}}
{{- $root := .root -}}
{{- if and $root.Values.imagePolicy $root.Values.imagePolicy.rejectMutableTags (not .allow) -}}
{{- $tag := toString (default "" .tag) -}}
{{- if or (eq $tag "") (eq $tag "latest") (hasPrefix "PENDIENTE" $tag) -}}
{{- fail (printf "imagePolicy.rejectMutableTags: %s tiene un tag mutable o inválido (%q). Fija un tag inmutable o usa allowMutableTag: true." .name $tag) -}}
{{- end -}}
{{- end -}}
{{- end }}

{{/*
Igual que la anterior, para items cuyo `image` ya trae el tag (cron, cronJobs).
*/}}
{{- define "ans-deploy.rejectMutableImage" -}}
{{- $root := .root -}}
{{- if and $root.Values.imagePolicy $root.Values.imagePolicy.rejectMutableTags (not .allow) -}}
{{- $image := toString (default "" .image) -}}
{{- if or (hasSuffix ":latest" $image) (not (contains ":" $image)) -}}
{{- fail (printf "imagePolicy.rejectMutableTags: %s usa una imagen sin tag o con :latest (%q). Fija un tag inmutable o usa allowMutableTag: true." .name $image) -}}
{{- end -}}
{{- end -}}
{{- end }}
