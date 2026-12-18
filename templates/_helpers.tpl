{{- define "pecule.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "pecule.fullname" -}}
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

{{- define "pecule.db.fullname" -}}
{{- printf "%s-db" (include "pecule.fullname" .) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "pecule.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "pecule.labels" -}}
helm.sh/chart: {{ include "pecule.chart" . }}
{{ include "pecule.selectorLabels" . }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{- define "pecule.selectorLabels" -}}
app.kubernetes.io/name: {{ include "pecule.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "pecule.db.selectorLabels" -}}
app.kubernetes.io/name: {{ include "pecule.name" . }}-db
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "pecule.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "pecule.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{- define "pecule.image" -}}
{{- printf "%s:%s" .Values.image.repository (default .Chart.AppVersion .Values.image.tag) }}
{{- end }}

{{- define "pecule.secretName" -}}
{{- default (include "pecule.fullname" .) .Values.secrets.existingSecret }}
{{- end }}

{{/* APP_URL : valeur donnée, sinon déduite de l'Ingress, sinon localhost (port-forward). */}}
{{- define "pecule.appUrl" -}}
{{- if .Values.config.appUrl }}
{{- .Values.config.appUrl | trimSuffix "/" }}
{{- else if and .Values.ingress.enabled .Values.ingress.hosts }}
{{- $scheme := ternary "https" "http" (not (empty .Values.ingress.tls)) }}
{{- printf "%s://%s" $scheme (index .Values.ingress.hosts 0).host }}
{{- else }}
{{- printf "http://localhost:%v" .Values.service.port }}
{{- end }}
{{- end }}

{{/* Valeur de secret : imposée, sinon conservée depuis le Secret existant, sinon tirée au hasard.
     Arguments : (list $ "CLE" "valeur donnée" longueur) */}}
{{- define "pecule.secretValue" -}}
{{- $root := index . 0 }}
{{- $key := index . 1 }}
{{- $given := index . 2 }}
{{- $len := index . 3 }}
{{- if $given }}
{{- $given }}
{{- else }}
{{- $s := lookup "v1" "Secret" $root.Release.Namespace (include "pecule.fullname" $root) }}
{{- if and $s $s.data (hasKey $s.data $key) }}
{{- index $s.data $key | b64dec }}
{{- else }}
{{- randAlphaNum $len }}
{{- end }}
{{- end }}
{{- end }}
