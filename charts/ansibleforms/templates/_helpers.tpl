{{- /*
  Names and labels, in one place.

  Every resource used to spell its own name and repeat its own label block, and
  the two drifted: the PVCs claimed app.kubernetes.io/instance: server, the
  Services claimed instance: mysql, and only the server Deployment carried
  managed-by and version. Worse, the Deployments, Services and ConfigMaps were
  named with plain literals ("server", "mysql", "mysql-my-cnf"), so two releases
  in one namespace fought over the same objects and each Service selected the
  other release's pods.
*/}}

{{- /*
  The value of app.kubernetes.io/name. The chart name unless overridden.
*/}}
{{- define "ansibleforms.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- /*
  The prefix every resource name is built from.

  This is the release name, not the usual "<release>-<chart>" of a scaffolded
  chart, and that is deliberate. The Secret, the Ingress and both PVCs have
  always been named "<release>-secrets", "<release>-ingress" and
  "<release>-{server,mysql}-pvc". Moving them to "<release>-<chart>-..." would
  rename the PVCs, and a renamed PVC is a new empty volume with the old one
  deleted underneath it. Keeping the release name as the prefix means this
  change renames only the objects that were actually broken, all of them
  stateless, and every existing volume is picked up exactly where it was.

  Set fullnameOverride if you want something else entirely.
*/}}
{{- define "ansibleforms.fullname" -}}
{{- if .Values.fullnameOverride -}}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}

{{- define "ansibleforms.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- /* Per component names. Truncated again: fullname can already be 63 long. */}}
{{- define "ansibleforms.server.fullname" -}}
{{- printf "%s-server" (include "ansibleforms.fullname" .) | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "ansibleforms.mysql.fullname" -}}
{{- printf "%s-mysql" (include "ansibleforms.fullname" .) | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- /*
  Storage, Secret and Ingress names. Unchanged from what the chart has always
  produced, for the reason spelled out above. They go through helpers anyway so
  there is a single place to look, and so the templates stop hand rolling
  printf on .Release.Name.
*/}}
{{- define "ansibleforms.server.pvcName" -}}
{{- printf "%s-server-pvc" (include "ansibleforms.fullname" .) -}}
{{- end -}}

{{- define "ansibleforms.mysql.pvcName" -}}
{{- printf "%s-mysql-pvc" (include "ansibleforms.fullname" .) -}}
{{- end -}}

{{- define "ansibleforms.ingressName" -}}
{{- printf "%s-ingress" (include "ansibleforms.fullname" .) -}}
{{- end -}}

{{- /*
  The Secret the server and MySQL both read. Either one the chart generates or
  one managed outside it (External Secrets, Sealed Secrets, SOPS).
*/}}
{{- define "ansibleforms.secretName" -}}
{{- $secrets := .Values.secrets | default dict -}}
{{- $secrets.existingSecret | default (printf "%s-secrets" (include "ansibleforms.fullname" .)) -}}
{{- end -}}

{{- /*
  The database user AnsibleForms connects with. Given in values, it is that. Left
  empty, an upgrade keeps the one the release's Secret already holds (an install
  made by an earlier chart connects as root, and its data directory has no other user),
  and a new install gets "ansibleforms", which the bundled MySQL creates with
  rights on the AnsibleForms schema only (root with a database of your own, as
  before : nothing creates the user there).

  Reading the Secret back needs a cluster. Rendered without one (helm template, and so
  Argo CD and Flux) an upgrade from 6.x would get "ansibleforms", a user its data
  directory does not have, and the app would never connect. So with the bundled MySQL
  and nothing to read, an empty user is refused: it has to be given. Empty otherwise
  when it cannot be known : an existingSecret on a cluster where it does not exist yet.
*/}}
{{- define "ansibleforms.dbUser" -}}
{{- $appMysql := (.Values.applications | default dict).mysql | default dict -}}
{{- $secrets := .Values.secrets | default dict -}}
{{- if $appMysql.user -}}
{{- $appMysql.user -}}
{{- else -}}
{{- $existing := (lookup "v1" "Secret" .Release.Namespace (include "ansibleforms.secretName" .)) | default dict -}}
{{- $user := dig "data" "DB_USER" "" $existing -}}
{{- $bundled := dig "enabled" true (.Values.mysql | default dict) -}}
{{- if $user -}}
{{- b64dec $user -}}
{{- else if and $bundled (not (lookup "v1" "Namespace" "" "kube-system")) -}}
{{- fail "\n\napplications.mysql.user is empty, and this is being rendered without a cluster to read (helm template, so Argo CD and Flux too), so the chart cannot tell which user the release already connects as.\n\nA release installed by chart 6.x connects as root, and its MySQL data directory has no other user. Guessing \"ansibleforms\" would point AnsibleForms at a user that does not exist, and it would never connect.\n\nSet applications.mysql.user:\n\n  root          to keep what a release from chart 6.x connects as\n  ansibleforms  on a new install: the bundled MySQL creates it, with rights on the AnsibleForms schema only\n\nWith secrets.existingSecret, give the DB_USER that Secret holds.\n" -}}
{{- else if not $secrets.existingSecret -}}
{{- /* the bundled MySQL creates "ansibleforms" ; a database of your own keeps the old default */ -}}
{{- if $bundled -}}ansibleforms{{- else -}}root{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{- /*
  Where the bundled MySQL's root password comes from, which is also what
  MYSQL_ROOT_PASSWORD holds in its pod:

  secret  containers.mysql.existingRootSecret
  keys    MYSQL_ROOT_PASSWORD in <release>-keys: given in values, or generated once
  app     DB_PASSWORD, the app's own
  ""      no bundled MySQL

  The image sets root's password only on an empty data directory, so the variable has to
  keep saying what that directory was made with: whoever signs in from inside the pod reads
  it. An install made by an earlier chart has DB_PASSWORD there. It is recognised by its PVC
  without a password recorded in <release>-keys, two objects that are kept and deleted
  together (keepOnUninstall). It is DB_PASSWORD too while the app connects as root.

  Without a cluster to read (helm template, and so Argo CD and Flux) a new install and an
  old one look the same, so nothing is generated: DB_PASSWORD unless one is given. Refusing
  to render instead would stop the sync of every release that works today.
*/}}
{{- define "ansibleforms.mysql.rootFrom" -}}
{{- $mysql := dig "mysql" (dict) (.Values.containers | default dict) | default dict -}}
{{- if or (ne (include "ansibleforms.app.enabled" .) "true") (not (dig "enabled" true (.Values.mysql | default dict))) -}}
{{- else if has (include "ansibleforms.dbUser" .) (list "" "root") -}}app
{{- else if $mysql.existingRootSecret -}}secret
{{- else if dig "mysql" "rootPassword" "" (.Values.applications | default dict) -}}keys
{{- else if dig "data" "MYSQL_ROOT_PASSWORD" "" (lookup "v1" "Secret" .Release.Namespace (include "ansibleforms.keysSecretName" .) | default dict) -}}keys
{{- else if not (lookup "v1" "Namespace" "" "kube-system") -}}app
{{- else if lookup "v1" "PersistentVolumeClaim" .Release.Namespace (include "ansibleforms.mysql.pvcName" .) -}}app
{{- else -}}keys
{{- end -}}
{{- end -}}

{{- /*
  Labels shared by everything the chart creates, commonLabels included. They go
  on the metadata of every object and on the pod template, but never on a
  selector: a Deployment selector is immutable, so a label added there could
  never be changed or removed again.
*/}}
{{- define "ansibleforms.labels" -}}
helm.sh/chart: {{ include "ansibleforms.chart" . }}
app.kubernetes.io/part-of: {{ include "ansibleforms.name" . }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
{{- with .Values.commonLabels }}
{{ toYaml . }}
{{- end }}
{{- end -}}

{{- /*
  commonAnnotations, for everything the chart creates. Empty by default, and
  `with` on the result skips the annotations key entirely when there is nothing
  to write, so an object that had no annotations still renders without one.
*/}}
{{- define "ansibleforms.annotations" -}}
{{- with .Values.commonAnnotations }}
{{- toYaml . }}
{{- end }}
{{- end -}}

{{- /*
  The annotations of what holds the data: the PVCs and the Secrets of generated keys.
  commonAnnotations, and helm.sh/resource-policy: keep while keepOnUninstall is on (the
  default), so helm uninstall leaves them and a reinstall of the release picks them up by
  name. Helm reads the policy from the chart's own templates only, which is why it is
  here and not something an uninstall could add. A resource-policy of commonAnnotations
  gives way to it rather than writing the key twice.
*/}}
{{- define "ansibleforms.keepOnUninstall" -}}
{{- /* Left out (a --set keepOnUninstall=null) it is the default: kept */ -}}
{{- ne (toString (index .Values "keepOnUninstall")) "false" -}}
{{- end -}}

{{- define "ansibleforms.keptAnnotations" -}}
{{- $common := .Values.commonAnnotations | default dict -}}
{{- if eq (include "ansibleforms.keepOnUninstall" .) "true" -}}
{{- $common = omit $common "helm.sh/resource-policy" -}}
helm.sh/resource-policy: keep
{{- with $common }}
{{ toYaml . }}
{{- end }}
{{- else -}}
{{- with $common }}
{{- toYaml . }}
{{- end }}
{{- end -}}
{{- end -}}

{{- /*
  Pod level scheduling, shared by both Deployments. Reads its settings from the
  component passed in as .component, with .root carrying the top of the chart so
  the release wide imagePullSecrets is still reachable.
*/}}
{{- define "ansibleforms.podScheduling" -}}
{{- $c := .component | default dict -}}
{{- /*
  indent 2 on every block, including the lists. A sequence written at the same
  column as its key is valid YAML and looks fine, but a mapping written that way
  is not: nodeSelector came out empty and its contents became sibling keys of
  the pod spec. Indenting everything the same way removes the difference.
*/}}
{{- with ($c.imagePullSecrets | default .root.Values.imagePullSecrets) }}
imagePullSecrets:
{{ toYaml . | indent 2 }}
{{- end }}
{{- with $c.nodeSelector }}
nodeSelector:
{{ toYaml . | indent 2 }}
{{- end }}
{{- with $c.tolerations }}
tolerations:
{{ toYaml . | indent 2 }}
{{- end }}
{{- with $c.affinity }}
affinity:
{{ toYaml . | indent 2 }}
{{- end }}
{{- with $c.topologySpreadConstraints }}
topologySpreadConstraints:
{{ toYaml . | indent 2 }}
{{- end }}
{{- with $c.priorityClassName }}
priorityClassName: {{ . }}
{{- end }}
{{- end -}}

{{- /*
  Selector labels. A Deployment selector is immutable once created, so nothing
  release specific or version specific may appear here beyond the three below.
*/}}
{{- define "ansibleforms.server.selectorLabels" -}}
app.kubernetes.io/name: {{ include "ansibleforms.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/component: server
{{- end -}}

{{- define "ansibleforms.mysql.selectorLabels" -}}
app.kubernetes.io/name: {{ include "ansibleforms.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/component: database
{{- end -}}

{{- define "ansibleforms.server.labels" -}}
{{ include "ansibleforms.labels" . }}
{{ include "ansibleforms.server.selectorLabels" . }}
{{- end -}}

{{- define "ansibleforms.mysql.labels" -}}
{{ include "ansibleforms.labels" . }}
{{ include "ansibleforms.mysql.selectorLabels" . }}
{{- end -}}

{{- /*
  HTTPS is documented as 0/1 and people write it unquoted, which makes it a
  number in YAML. toString takes both forms.
*/}}
{{- define "ansibleforms.server.https" -}}
{{- $env := (((.Values.applications | default dict).server | default dict).env | default dict) -}}
{{- if eq (toString ($env.HTTPS | default "0")) "1" -}}true{{- else -}}false{{- end -}}
{{- end -}}

{{- /*
  The port the application listens on, and the scheme to reach it with. Derived
  in one place so the container, the Service and every probe cannot disagree.
  The Ingress does not use these at all any more: it points at the Service port
  by name, which is what stopped it from hardcoding 80 against a Service that
  had moved to 443.
*/}}
{{- define "ansibleforms.server.port" -}}
{{- if eq (include "ansibleforms.server.https" .) "true" -}}443{{- else -}}80{{- end -}}
{{- end -}}

{{- /*
  BASE_URL, as the app reads it: "" or "/subpath", no slash on the end. The app serves
  everything under it, its probe endpoints included, so the probe paths are prefixed with it.
*/}}
{{- define "ansibleforms.server.basePath" -}}
{{- $env := (((.Values.applications | default dict).server | default dict).env | default dict) -}}
{{- $base := trimAll "/" (trim (toString ($env.BASE_URL | default ""))) -}}
{{- if $base -}}{{- printf "/%s" $base -}}{{- end -}}
{{- end -}}

{{- /*
  Whether the chart sets TRUST_PROXY=1. Behind the Ingress every connection comes from the
  controller, so without it the app takes the controller's address for every user: the
  audit trail names the controller, and the per-address sign-in limits
  (LOGIN_MAX_FAILURES_PER_IP, AUTH_RATE_LIMIT) hold everybody back at once. One hop is a
  single controller, which writes or appends the X-Forwarded-For entry the app then reads,
  so a client cannot choose it. Only with the Service a ClusterIP: a NodePort or a
  LoadBalancer reaches the app without the controller, and there X-Forwarded-For is
  whatever the client sent. Never over a TRUST_PROXY of the user's.
*/}}
{{- define "ansibleforms.server.trustProxyDefault" -}}
{{- $env := (((.Values.applications | default dict).server | default dict).env | default dict) -}}
{{- $set := hasKey $env "TRUST_PROXY" -}}
{{- range $e := (dig "server" "extraEnv" (list) (.Values.containers | default dict)) -}}
{{- if eq (toString $e.name) "TRUST_PROXY" -}}{{- $set = true -}}{{- end -}}
{{- end -}}
{{- $type := dig "server" "type" "ClusterIP" (.Values.services | default dict) | default "ClusterIP" -}}
{{- if and (dig "enabled" false (.Values.ingress | default dict)) (eq $type "ClusterIP") (not $set) -}}true{{- else -}}false{{- end -}}
{{- end -}}

{{- define "ansibleforms.server.scheme" -}}
{{- if eq (include "ansibleforms.server.https" .) "true" -}}HTTPS{{- else -}}HTTP{{- end -}}
{{- end -}}

{{- /*
  The host the server connects to. Defaults to the MySQL this chart deploys,
  whose Service name now follows the release, so it can no longer be a literal.
*/}}
{{- define "ansibleforms.mysql.host" -}}
{{- $mysql := ((.Values.applications | default dict).mysql | default dict) -}}
{{- $mysql.host | default (include "ansibleforms.mysql.fullname" .) -}}
{{- end -}}

{{- /*
  A root init container and runAsNonRoot cannot both be true.

  The chart used to ship a "prepare-persistent-volume" init container running as
  root purely to chown the volume, and fsGroup does that job now. Anyone
  upgrading with their own copy of values.yaml still has it, and the combination
  fails in a way that is hard to read: helm reports the release as deployed and
  the pod sits in Init:CreateContainerConfigError with

    Error: container's runAsUser breaks non-root policy

  Better to refuse the render and say which value to change.

  hasKey rather than a default: runAsUser 0 is exactly the value that `default`
  treats as absent, so the obvious spelling of this check never fires.
*/}}
{{- define "ansibleforms.assertNoRootInitContainer" -}}
{{- $c := .component | default dict -}}
{{- $key := .key -}}
{{- $podSec := ($c.podSecurityContext | default dict) -}}
{{- if $podSec.runAsNonRoot -}}
{{- range ($c.initContainers | default list) -}}
{{- $sc := (.securityContext | default dict) -}}
{{- if and (hasKey $sc "runAsUser") (eq (toString $sc.runAsUser) "0") -}}
{{- fail (printf "\n\ncontainers.%s.initContainers has \"%s\" running as root (runAsUser: 0), while containers.%s.podSecurityContext sets runAsNonRoot: true.\n\nThe kubelet refuses that combination outright and the pod never starts.\n\nThe chart no longer ships that init container. containers.%s.podSecurityContext.fsGroup asks the kubelet to take ownership of the volume instead, which is cheaper and is the only form the restricted Pod Security Standard accepts. Drop it from your values.\n\nIf your storage ignores fsGroup and you really need the chown, set containers.%s.podSecurityContext to null and keep the init container. It has to be null rather than {}, because Helm merges your values over the chart's own and an empty map changes nothing. The release will then not be installable where restricted is enforced.\n" $key .name $key $key $key) -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{- /*
  The container security context and the pod one are a matched pair.

  containers.mysql.securityContext drops every capability and forbids privilege
  escalation, which is only safe because the pod already runs as uid 999. Clear
  the pod context alone and the image goes back to starting as root and dropping
  to the mysql user with setgid, which those very settings block:

    [ERROR] [Server] setgid: Operation not permitted
    [ERROR] [Server] Aborting

  A CrashLoopBackOff with that buried in the log is a bad afternoon, so refuse
  the render and name both values.

  The server is not caught by this and should not be: its container context
  establishes uid 1000 on its own, so it never needs to step down from root.
*/}}
{{- define "ansibleforms.assertSecurityContextsAgree" -}}
{{- $c := .component | default dict -}}
{{- $key := .key -}}
{{- $pod := ($c.podSecurityContext | default dict) -}}
{{- $ctr := ($c.securityContext | default dict) -}}
{{- $restricted := or (eq (toString (dig "allowPrivilegeEscalation" true $ctr)) "false") (has "ALL" (dig "capabilities" "drop" (list) $ctr)) -}}
{{- $nonRoot := or $pod.runAsNonRoot $ctr.runAsNonRoot -}}
{{- if and (hasKey $pod "runAsUser") (ne (toString $pod.runAsUser) "0") -}}{{- $nonRoot = true -}}{{- end -}}
{{- if and (hasKey $ctr "runAsUser") (ne (toString $ctr.runAsUser) "0") -}}{{- $nonRoot = true -}}{{- end -}}
{{- if and $restricted (not $nonRoot) -}}
{{- fail (printf "\n\ncontainers.%s.securityContext drops capabilities or forbids privilege escalation, but nothing makes the pod run as a non-root user.\n\nThe image starts as root and steps down to its own user with setgid, and those settings block exactly that. The container starts and dies with \"setgid: Operation not permitted\", over and over.\n\nThe two contexts belong together. Either keep both as the chart ships them, or clear both: set containers.%s.securityContext to null as well as containers.%s.podSecurityContext.\n" $key $key $key) -}}
{{- end -}}
{{- end -}}

{{- /*
  Annotations that make a configuration change actually reach the container.

  Nothing here rolled a pod when its configuration changed. The Secret would be
  updated and the running process kept the environment it started with; the
  my.cnf ConfigMap would be updated and the file inside the container never
  moved at all, because it is mounted with subPath and subPath mounts are frozen
  at pod creation. Measured on a live release: the ConfigMap asked for
  innodb_buffer_pool_size 256M, the file in the pod still read "[mysqld]" and
  MySQL was running on the 128M default.

  A checksum of what the chart renders, written into the pod template, turns
  that into an ordinary rollout.
*/}}
{{- define "ansibleforms.ownedConfigChecksums" -}}
{{- $root := .root -}}
{{- $out := dict -}}
{{- if dig "enabled" true ($root.Values.rollOnChange | default dict) -}}
{{- $_ := set $out "checksum/secret" (include "ansibleforms.secretChecksum" $root) -}}
{{- if .withMyCnf -}}
{{- $_ := set $out "checksum/my-cnf" (include (print $root.Template.BasePath "/mysql-configmap-my-cnf.yaml") $root | sha256sum) -}}
{{- /* Only with a root password in values, so a release without one keeps its pod template */ -}}
{{- $rootPassword := toString (dig "mysql" "rootPassword" "" ($root.Values.applications | default dict) | default "") -}}
{{- if and $rootPassword (eq (include "ansibleforms.mysql.rootFrom" $root) "keys") -}}
{{- $_ := set $out "checksum/mysql-root" ($rootPassword | sha256sum) -}}
{{- end -}}
{{- end -}}
{{- /* The keys and the chart's seed, as the values declare them: read once, at pod start */ -}}
{{- if .withForms -}}
{{- $session := toString (dig "server" "env" "ACCESS_TOKEN_SECRET" "" ($root.Values.applications | default dict)) -}}
{{- $token := toString (dig "rte" "token" "" ($root.Values.applications | default dict)) -}}
{{- $seed := ternary (include "ansibleforms.rte.seed" $root) "" (eq (include "ansibleforms.rte.seedEnabled" $root) "true") -}}
{{- $_ := set $out "checksum/keys" (printf "%s|%s|%s" $session $token $seed | sha256sum) -}}
{{- end -}}
{{- if and .withForms (dig "external" false ($root.Values.rollOnChange | default dict)) -}}
{{- $_ := set $out "checksum/external-config" (include "ansibleforms.externalConfigChecksum" $root) -}}
{{- end -}}
{{- end -}}
{{- toYaml $out -}}
{{- end -}}

{{- /*
  The same idea for the objects the chart does not own: a Secret supplied
  through secrets.existingSecret, and the ConfigMaps holding config.yaml, the
  form files and custom.js.

  Reading them means a lookup against the cluster, and lookup returns nothing
  during `helm template`. Anything that renders first and applies afterwards,
  Argo CD and Flux included, would therefore see a checksum that differs from
  the one an install produces. That is why rollOnChange.external is off by
  default.
*/}}
{{- define "ansibleforms.externalConfigChecksum" -}}
{{- $parts := list -}}
{{- $secrets := (.Values.secrets | default dict) -}}
{{- if $secrets.existingSecret -}}
{{- $found := lookup "v1" "Secret" .Release.Namespace $secrets.existingSecret -}}
{{- if $found -}}{{- $parts = append $parts (toString ($found.data | default dict)) -}}{{- end -}}
{{- end -}}
{{- $forms := (.Values.forms | default dict) -}}
{{- range $key := (list "configMap" "extraFormsConfigMap" "customJs") -}}
{{- $mount := (dig $key (dict) $forms) -}}
{{- if and $mount.enabled $mount.name -}}
{{- $found := lookup "v1" "ConfigMap" $.Release.Namespace $mount.name -}}
{{- if $found -}}{{- $parts = append $parts (toString ($found.data | default dict)) -}}{{- end -}}
{{- end -}}
{{- end -}}
{{- $parts | join "|" | sha256sum -}}
{{- end -}}

{{- /*
  The credentials the values file declares, hashed. Not the rendered Secret,
  which is what this did at first and which was wrong twice over.

  Re-rendering secrets.yaml evaluates it a second time, and with
  secrets.generate on that second pass calls randAlphaNum again, so the Secret
  was written with one set of values and the annotation held the hash of
  another. It corrected itself on the next upgrade, at the cost of a rollout
  nobody asked for.

  The rendered Secret also carries the chart version in its labels, so the hash
  moved on every chart bump whether or not a credential had.

  Hashing what the values declare fixes both. A generated value is not
  configuration anybody wrote down: it is created once, read back on every
  upgrade afterwards and never changes, so it has nothing to contribute here.
  Change a password in your values and this moves, which is the whole point.
*/}}
{{- define "ansibleforms.secretChecksum" -}}
{{- $secrets := (.Values.secrets | default dict) -}}
{{- if $secrets.existingSecret -}}
{{- /* Not ours to watch. rollOnChange.external is the switch for that one. */ -}}
{{- "" | sha256sum -}}
{{- else -}}
{{- $mysql := ((.Values.applications | default dict).mysql | default dict) -}}
{{- $env := (((.Values.applications | default dict).server | default dict).env | default dict) -}}
{{- $placeholders := list "<ENTER_PASSWORD_HERE>" "<ENTER_SECRET_HERE>" "" -}}
{{- $parts := list -}}
{{- range $value := (list
      ($mysql.user | default "root")
      ($env.ADMIN_USERNAME | default "admin")
      ($mysql.password | default "")
      ($env.ENCRYPTION_SECRET | default "")
      ($env.ADMIN_PASSWORD | default "")) -}}
{{- $v := toString $value -}}
{{- $parts = append $parts (ternary "" $v (has $v $placeholders)) -}}
{{- end -}}
{{- $parts | join "|" | sha256sum -}}
{{- end -}}
{{- end -}}

{{- /*
  The RTE. AnsibleForms 7 runs no playbook in the app: an RTE runs them, and the chart puts
  one in the server pod. These helpers say whether it runs, where its token lives and
  whether the chart registers it with the app through a config seed of its own.
*/}}
{{- define "ansibleforms.rte.enabled" -}}
{{- /* builder mode runs no RTE: no Go Runner, no RBAC, no RTE_TOKEN of the app's */ -}}
{{- if and (ne (include "ansibleforms.builder.enabled" .) "true") (dig "rte" "enabled" true (.Values.containers | default dict)) -}}true{{- else -}}false{{- end -}}
{{- end -}}

{{- define "ansibleforms.rte.port" -}}
{{- dig "rte" "port" 8000 (.Values.containers | default dict) -}}
{{- end -}}

{{- /*
  The address the app dials the RTE on: 127.0.0.1, since both share the pod. The seed
  writes it as the url of the runner's RTE credential, and the NOTES show it for a runner
  added by hand.
*/}}
{{- define "ansibleforms.rte.url" -}}
{{- printf "http://127.0.0.1:%v" (include "ansibleforms.rte.port" .) -}}
{{- end -}}

{{- /*
  The token is kept apart from <release>-secrets on purpose. That Secret may be one the
  user manages (secrets.existingSecret), and asking everybody who does to add a key before
  the next upgrade would turn a new feature into a broken rollout. It lives in
  <release>-keys, which is always the chart's, unless containers.rte.existingTokenSecret
  names another.
*/}}
{{- define "ansibleforms.keysSecretName" -}}
{{- printf "%s-keys" (include "ansibleforms.fullname" .) -}}
{{- end -}}

{{- /*
  Whether the chart provides ACCESS_TOKEN_SECRET. Not when containers.server.extraEnv
  sets it, from a Secret of the user's: the chart then writes neither the key nor the
  variable, so nothing is generated that nobody reads.
*/}}
{{- define "ansibleforms.sessionKeyOwned" -}}
{{- $found := false -}}
{{- range $e := (dig "server" "extraEnv" (list) (.Values.containers | default dict)) -}}
{{- if eq (toString $e.name) "ACCESS_TOKEN_SECRET" -}}{{- $found = true -}}{{- end -}}
{{- end -}}
{{- if $found -}}false{{- else -}}true{{- end -}}
{{- end -}}

{{- define "ansibleforms.rte.tokenSecretName" -}}
{{- $rte := dig "rte" (dict) (.Values.containers | default dict) -}}
{{- $rte.existingTokenSecret | default (include "ansibleforms.keysSecretName" .) -}}
{{- end -}}

{{- define "ansibleforms.rte.tokenSecretKey" -}}
{{- $rte := dig "rte" (dict) (.Values.containers | default dict) -}}
{{- if $rte.existingTokenSecret -}}{{- $rte.existingTokenSecretKey | default "RTE_TOKEN" -}}{{- else -}}RTE_TOKEN{{- end -}}
{{- end -}}

{{- define "ansibleforms.rte.seedName" -}}
{{- printf "%s-rte-seed" (include "ansibleforms.fullname" .) | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- /*
  The app reads one config seed, from CONFIG_SEED_PATH. When the user already points it at
  a seed of their own, the chart's would replace it, so the chart steps aside and the
  runner goes into their seed instead.
*/}}
{{- define "ansibleforms.rte.userSeed" -}}
{{- $env := (((.Values.applications | default dict).server | default dict).env | default dict) -}}
{{- $found := hasKey $env "CONFIG_SEED_PATH" -}}
{{- range $e := (dig "server" "extraEnv" (list) (.Values.containers | default dict)) -}}
{{- if eq (toString $e.name) "CONFIG_SEED_PATH" -}}{{- $found = true -}}{{- end -}}
{{- end -}}
{{- if $found -}}true{{- else -}}false{{- end -}}
{{- end -}}

{{- define "ansibleforms.rte.seedEnabled" -}}
{{- if and (eq (include "ansibleforms.rte.enabled" .) "true")
           (dig "rte" "seedRunner" true (.Values.containers | default dict))
           (eq (include "ansibleforms.rte.userSeed" .) "false") -}}true{{- else -}}false{{- end -}}
{{- end -}}

{{- define "ansibleforms.rte.seed" -}}
{{- $rte := dig "rte" (dict) (.Values.containers | default dict) -}}
# Written by the AnsibleForms Helm chart: the RTE in the server pod, as the default runner.
# The app dials it (inbound) and signs in with the credential below, whose token is read
# from the environment when the seed is applied.
version: 1
credentials:
  items:
    - name: {{ $rte.runnerName | default "rte" | quote }}
      credential_type: rte
      description: "The RTE_TOKEN of the RTE in the server pod, and its address"
      url: {{ include "ansibleforms.rte.url" . | quote }}
      password: "${RTE_TOKEN}"
runners:
  items:
    - name: {{ $rte.runnerName | default "rte" | quote }}
      type: rte
      rte_mode: inbound
      description: "The RTE in the server pod, from the Helm chart"
      credential: {{ $rte.runnerName | default "rte" | quote }}
      is_default: true
{{- end -}}

{{- /*
  Runner mode. With runner.enabled the chart installs an RTE on its own, a Runner that dials
  an AnsibleForms app installed elsewhere (RTE_MODE=outbound): no app, no database, no
  Service and no Ingress. Every template of the app checks this helper and renders nothing
  in that mode, and the runner's own templates render only in it.
*/}}
{{- define "ansibleforms.runner.enabled" -}}
{{- if dig "enabled" false (.Values.runner | default dict) -}}true{{- else -}}false{{- end -}}
{{- end -}}

{{- /*
  Whether the app itself is installed: the server, MySQL, the Service, the Ingress, the
  config seed and their Secrets. Not in runner mode nor in builder mode, which install
  only a Runner or only a builder dialing an app installed elsewhere. Every template of the
  app checks this helper.
*/}}
{{- define "ansibleforms.app.enabled" -}}
{{- if or (eq (include "ansibleforms.runner.enabled" .) "true") (eq (include "ansibleforms.builder.enabled" .) "true") -}}false{{- else -}}true{{- end -}}
{{- end -}}

{{- /*
  The Go Runner (containers.rte.podPerJob.enabled, on by default): the RTE container, in the
  server pod or in runner mode, runs each job in a pod of its own, which its service account
  needs a Role for. False when no RTE runs at all (containers.rte.enabled false, outside
  runner mode) or with podPerJob off, which runs the RTE in Node.js as before.
*/}}
{{- define "ansibleforms.rte.podPerJob" -}}
{{- $containers := (.Values.containers | default dict) -}}
{{- $runs := or (eq (include "ansibleforms.runner.enabled" .) "true") (eq (include "ansibleforms.rte.enabled" .) "true") -}}
{{- if and $runs (dig "rte" "podPerJob" "enabled" true $containers) -}}true{{- else -}}false{{- end -}}
{{- end -}}

{{- /*
  The service account of the pod the RTE runs in, the server's or the runner's:
  containers.server.serviceAccountName, else with the Go Runner the one the chart makes
  (<release>-rte), else the namespace default.
*/}}
{{- define "ansibleforms.rte.serviceAccountName" -}}
{{- $named := dig "server" "serviceAccountName" "" (.Values.containers | default dict) -}}
{{- if $named -}}{{ $named }}
{{- else if eq (include "ansibleforms.rte.podPerJob" .) "true" -}}{{ include "ansibleforms.runner.fullname" . }}
{{- else -}}default{{- end -}}
{{- end -}}

{{- /* The labels of the RTE's own objects (its RBAC): the runner's in runner mode, else the server's */}}
{{- define "ansibleforms.rte.labels" -}}
{{- if eq (include "ansibleforms.runner.enabled" .) "true" -}}
{{ include "ansibleforms.runner.labels" . }}
{{- else -}}
{{ include "ansibleforms.server.labels" . }}
{{- end -}}
{{- end -}}

{{- /*
  The Go Runner's environment, the same in the server pod and in runner mode: the engine, the
  jobs' image, its own image (its binary copied into each job's pod), the jobs' pull secrets,
  the paths of its container mounted into every job's pod (RTE_JOB_MOUNTS), its own pod's
  name, which it reads those volumes from, where the jobs' pods run and what they ask for
  (RTE_JOB_NODE_SELECTOR, _TOLERATIONS, _AFFINITY, _PRIORITY_CLASS_NAME, _RESOURCES), and how
  long an attach to a job's pod is retried (RTE_JOB_ATTACH_RETRY_SECONDS,
  _ATTACH_BACKOFF_SECONDS). Each mount is checked here, so a path the Runner would refuse at its
  first job is refused at render time instead.
*/}}
{{- define "ansibleforms.rte.goEnv" -}}
{{- $containers := (.Values.containers | default dict) -}}
{{- $rte := ($containers.rte | default dict) -}}
{{- $server := ($containers.server | default dict) -}}
{{- $podPerJob := ($rte.podPerJob | default dict) -}}
- name: RTE_ENGINE
  value: "kubernetes"
- name: RTE_IMAGE
  value: {{ $rte.image | required "containers.rte.image is required: the jobs' pods run it" | quote }}
- name: RTE_RUNNER_IMAGE
  value: {{ $podPerJob.image | required "containers.rte.podPerJob.image is required with containers.rte.podPerJob.enabled" | quote }}
{{- $pull := list }}
{{- range ($server.imagePullSecrets | default .Values.imagePullSecrets) }}
{{- $pull = append $pull .name }}
{{- end }}
{{- if $pull }}
- name: RTE_IMAGE_PULL_SECRETS
  value: {{ join "," $pull | quote }}
{{- end }}
{{- $mounts := list }}
{{- range $i, $m := ($podPerJob.mounts | default list) }}
{{- $from := toString ($m.path | default "") }}
{{- $to := toString ($m.mountPath | default "") }}
{{- if not (and (regexMatch "^/[^,:]*$" $from) (regexMatch "^/[^,:]*$" $to)) }}
{{- fail (printf "\n\ncontainers.rte.podPerJob.mounts[%d] is path %q, mountPath %q.\n\nBoth are absolute paths without a comma or a colon: path in the RTE container, on one of its volumes, and mountPath in each job's pod.\n" $i $from $to) }}
{{- end }}
{{- $mounts = append $mounts (printf "%s:%s%s" $from $to (ternary ":rw" "" (eq (toString $m.readWrite) "true"))) }}
{{- end }}
{{- if $mounts }}
- name: RTE_JOB_MOUNTS
  value: {{ join "," $mounts | quote }}
{{- end }}
{{- with $podPerJob.nodeSelector }}
- name: RTE_JOB_NODE_SELECTOR
  value: {{ toJson . | quote }}
{{- end }}
{{- with $podPerJob.tolerations }}
- name: RTE_JOB_TOLERATIONS
  value: {{ toJson . | quote }}
{{- end }}
{{- with $podPerJob.affinity }}
- name: RTE_JOB_AFFINITY
  value: {{ toJson . | quote }}
{{- end }}
{{- with $podPerJob.priorityClassName }}
- name: RTE_JOB_PRIORITY_CLASS_NAME
  value: {{ . | quote }}
{{- end }}
{{- with $podPerJob.resources }}
- name: RTE_JOB_RESOURCES
  value: {{ toJson . | quote }}
{{- end }}
{{- /* not with: 0 (no retry) is a value, and only null leaves the Runner's default */}}
{{- if not (kindIs "invalid" $podPerJob.attachRetrySeconds) }}
- name: RTE_JOB_ATTACH_RETRY_SECONDS
  value: {{ $podPerJob.attachRetrySeconds | int | quote }}
{{- end }}
{{- with $podPerJob.attachBackoffSeconds }}
- name: RTE_JOB_ATTACH_BACKOFF_SECONDS
  value: {{ . | int | quote }}
{{- end }}
- name: POD_NAME
  valueFrom:
    fieldRef:
      fieldPath: metadata.name
{{- end -}}

{{- /* The runner's Deployment, the prefix of its claim, and the RTE's RBAC in both modes */}}
{{- define "ansibleforms.runner.fullname" -}}
{{- printf "%s-rte" (include "ansibleforms.fullname" .) | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "ansibleforms.runner.pvcName" -}}
{{- printf "%s-rte-pvc" (include "ansibleforms.fullname" .) -}}
{{- end -}}

{{- /*
  The runner name it joins as (RTE_NAME): runner.name, else the release name. The app keys
  the runner on it, so it has to stay the same across restarts, which the RTE's own default
  (its node id, made of the pod's host name) does not.
*/}}
{{- define "ansibleforms.runner.name" -}}
{{- (.Values.runner | default dict).name | default .Release.Name -}}
{{- end -}}

{{- /* The app's address, without a slash on the end: the RTE adds the socket's path to it */}}
{{- define "ansibleforms.runner.appUrl" -}}
{{- trimSuffix "/" (trim (toString ((.Values.runner | default dict).appUrl | default ""))) -}}
{{- end -}}

{{- /*
  What runner mode cannot do without. Refused at render time, with the value to set, rather
  than a pod that dials nowhere or a name the app refuses on every attempt.
*/}}
{{- /* Runner mode and builder mode are one release each */}}
{{- define "ansibleforms.modes.validate" -}}
{{- if and (eq (include "ansibleforms.runner.enabled" .) "true") (eq (include "ansibleforms.builder.enabled" .) "true") -}}
{{- fail "\n\nrunner.enabled and builder.enabled are both true.\n\nOne release installs a Runner or a builder, not both. Install them as two releases, one with runner.enabled and one with builder.enabled.\n" -}}
{{- end -}}
{{- end -}}

{{- define "ansibleforms.runner.validate" -}}
{{- include "ansibleforms.modes.validate" . -}}
{{- $url := include "ansibleforms.runner.appUrl" . -}}
{{- if not $url -}}
{{- fail "\n\nrunner.enabled is true but runner.appUrl is empty.\n\nIn runner mode the chart installs only an RTE, which dials an AnsibleForms app installed elsewhere. Set runner.appUrl to that app's address as people open it, with its BASE_URL if any:\n\n  --set runner.appUrl=https://forms.example.com\n" -}}
{{- end -}}
{{- if not (regexMatch "^https?://[^/\\s]+" $url) -}}
{{- fail (printf "\n\nrunner.appUrl is %q, which is not an http:// or https:// address.\n\nSet it to the app's address as people open it, such as https://forms.example.com.\n" $url) -}}
{{- end -}}
{{- $name := include "ansibleforms.runner.name" . -}}
{{- if not (regexMatch "^[A-Za-z0-9._:@-]+$" $name) -}}
{{- fail (printf "\n\nrunner.name is %q. A runner name takes letters, digits and . _ - : @ only.\n" $name) -}}
{{- end -}}
{{- end -}}

{{- define "ansibleforms.runner.selectorLabels" -}}
app.kubernetes.io/name: {{ include "ansibleforms.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/component: runner
{{- end -}}

{{- define "ansibleforms.runner.labels" -}}
{{ include "ansibleforms.labels" . }}
{{ include "ansibleforms.runner.selectorLabels" . }}
{{- end -}}

{{- /*
  Builder mode. With builder.enabled the chart installs only the RTE builder
  (ansibleforms/builder, the image ansibleforms-rte-builder): it dials an AnsibleForms app
  installed elsewhere, as a Runner in runner mode does, and builds the RTE images the app's
  Designer defines with BuildKit, then pushes them to their registry. No app, no database,
  no Service, no Ingress, and no RTE. Runner mode and builder mode are one release each.
*/}}
{{- define "ansibleforms.builder.enabled" -}}
{{- if dig "enabled" false (.Values.builder | default dict) -}}true{{- else -}}false{{- end -}}
{{- end -}}

{{- /* The builder's Deployment and its claim */}}
{{- define "ansibleforms.builder.fullname" -}}
{{- printf "%s-builder" (include "ansibleforms.fullname" .) | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "ansibleforms.builder.pvcName" -}}
{{- printf "%s-builder-pvc" (include "ansibleforms.fullname" .) -}}
{{- end -}}

{{- /*
  The name it joins as (RTE_NAME): builder.name, else the release name. The app keys the
  builder on it, so it stays the same across restarts, which the builder's own default
  (builder-<hostname>-<port>, the pod's name) does not.
*/}}
{{- define "ansibleforms.builder.name" -}}
{{- (.Values.builder | default dict).name | default .Release.Name -}}
{{- end -}}

{{- /* The app's address, without a slash on the end: the builder adds the socket's path */}}
{{- define "ansibleforms.builder.appUrl" -}}
{{- trimSuffix "/" (trim (toString ((.Values.builder | default dict).appUrl | default ""))) -}}
{{- end -}}

{{- /* Where its own token lives: builder.existingTokenSecret, else <release>-keys */}}
{{- define "ansibleforms.builder.tokenSecretName" -}}
{{- (.Values.builder | default dict).existingTokenSecret | default (include "ansibleforms.keysSecretName" .) -}}
{{- end -}}

{{- define "ansibleforms.builder.tokenSecretKey" -}}
{{- $b := (.Values.builder | default dict) -}}
{{- if $b.existingTokenSecret -}}{{- $b.existingTokenSecretKey | default "RTE_TOKEN" -}}{{- else -}}RTE_TOKEN{{- end -}}
{{- end -}}

{{- /*
  Whether it builds with a BuildKit of its own, the rootless buildkitd it starts in its
  container, which needs the relaxed security context of builder-deployment.yaml. False
  with builder.buildkitHost, a BuildKit it reaches over the network instead.
*/}}
{{- define "ansibleforms.builder.ownBuildkit" -}}
{{- if trim (toString ((.Values.builder | default dict).buildkitHost | default "")) -}}false{{- else -}}true{{- end -}}
{{- end -}}

{{- /*
  What builder mode cannot do without, refused at render time with the value to set: the
  app's address, a name the app takes, and runner mode off, since one release installs
  one of the two.
*/}}
{{- define "ansibleforms.builder.validate" -}}
{{- include "ansibleforms.modes.validate" . -}}
{{- $url := include "ansibleforms.builder.appUrl" . -}}
{{- if not $url -}}
{{- fail "\n\nbuilder.enabled is true but builder.appUrl is empty.\n\nIn builder mode the chart installs only the RTE builder, which dials an AnsibleForms app installed elsewhere. Set builder.appUrl to that app's address as people open it, with its BASE_URL if any:\n\n  --set builder.appUrl=https://forms.example.com\n" -}}
{{- end -}}
{{- if not (regexMatch "^https?://[^/\\s]+" $url) -}}
{{- fail (printf "\n\nbuilder.appUrl is %q, which is not an http:// or https:// address.\n\nSet it to the app's address as people open it, such as https://forms.example.com.\n" $url) -}}
{{- end -}}
{{- $name := include "ansibleforms.builder.name" . -}}
{{- if not (regexMatch "^[A-Za-z0-9._:@-]+$" $name) -}}
{{- fail (printf "\n\nbuilder.name is %q. A builder name takes letters, digits and . _ - : @ only.\n" $name) -}}
{{- end -}}
{{- end -}}

{{- define "ansibleforms.builder.selectorLabels" -}}
app.kubernetes.io/name: {{ include "ansibleforms.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/component: builder
{{- end -}}

{{- define "ansibleforms.builder.labels" -}}
{{ include "ansibleforms.labels" . }}
{{ include "ansibleforms.builder.selectorLabels" . }}
{{- end -}}
