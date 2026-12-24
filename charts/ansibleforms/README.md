# AnsibleForms Helm Chart

This Helm chart deploys the AnsibleForms application and its MySQL database on Kubernetes. It is designed for flexibility, security, and ease of use in both development and production environments.

## Features

- Deploys AnsibleForms and MySQL with configurable images and resources
- Runs each playbook in a pod of its own, through the Go Runner next to the app, as AWX does
- Installs a Runner on its own (`runner.enabled`) that dials an app elsewhere and joins it
- Installs the RTE builder on its own (`builder.enabled`), which builds the Designer's RTE images
- Handles all sensitive data (DB credentials, admin credentials, encryption secret) via Kubernetes Secrets
- All application environment variables are configurable via `values.yaml`
- Storage class and size for both server and MySQL are configurable
- Supports both **dynamic provisioning** (StorageClass-based) and **pre-created static PVs**
- Ingress is optional and highly customizable (hostname, TLS, annotations, etc.)
- Service type (ClusterIP, LoadBalancer, NodePort) is configurable, with support for static LoadBalancer IPs
- (Optional) Support for managing `config.yaml`, the form files and `custom.js` via ConfigMaps

Every value, its type, default and a one-line description: [VALUES.md](VALUES.md).

## Installing

From the chart repository:

```bash
helm repo add ansibleforms https://ansibleforms.com/helm-charts/
helm repo update
helm show values ansibleforms/ansibleforms > my_values.yaml
# edit my_values.yaml, then
helm upgrade --install ansibleforms ansibleforms/ansibleforms \
  --namespace ansibleforms --create-namespace \
  --values my_values.yaml
```

Or straight from the OCI registry, no repository to add:

```bash
helm show values oci://ghcr.io/ansibleforms/charts/ansibleforms > my_values.yaml
helm upgrade --install ansibleforms oci://ghcr.io/ansibleforms/charts/ansibleforms \
  --namespace ansibleforms --create-namespace \
  --values my_values.yaml
```

Pin the chart version in anything that runs unattended, for example
`--version 7.0.0`, so a new release never lands on its own. The chart version is the
AnsibleForms version it installs, so `--version "~7.0"` stays on AnsibleForms 7.0 and its fixes.

The chart repository lives at `https://ansibleforms.com/helm-charts/`. It used to be served
from `https://ansibleforms.github.io/ansibleforms-helm/` and later
`https://ansibleforms.github.io/helm-charts/`; neither answers any more. If you added it under
one of those addresses, point it at the current one:

```bash
helm repo remove ansibleforms
helm repo add ansibleforms https://ansibleforms.com/helm-charts/
```

## Usage

### 1. Clone the Helm chart and values.yaml

Only needed if you want to work on the chart itself rather than install it.

```bash
git clone https://github.com/ansibleforms/helm-charts
cp ./helm-charts/charts/ansibleforms/values.yaml my_values.yaml
```

### 2. Configure your values

Update the `my_values.yaml` to your taste.

#### Minimalistic example without ingress (dynamic storage with a StorageClass)

```yaml
applications:
  server:
    env:
      HTTPS: 1 # auto sets port to 443
      ENCRYPTION_SECRET: "Abc123Abc123Abc123Abc123Abc123Abc1" # optional but recommended, 32 chars random string

storages:
  server:
    className: longhorn   # example dynamic StorageClass
    size: 5Gi
  mysql:
    className: longhorn
    size: 5Gi

services:
  server:
    type: LoadBalancer
    loadbalancer:
      ip: 10.0.0.1        # AnsibleForms will be available at https://10.0.0.1
```

#### Extended example with ingress

```yaml
applications:
  server:
    env:
      HTTPS: 0 # auto sets ports on 80 or 443
      # ...other env vars (see values.yaml for all options)
      ENCRYPTION_SECRET: "Abc123Abc123Abc123Abc123Abc123Abc1"
      ADMIN_USERNAME: admin
      ADMIN_PASSWORD: MyAppPassword1!!
  mysql:
    user: ansibleforms # root to keep a release from chart 6.x as it is
    password: MyDbPassword1!!

storages:
  server:
    className: nfs-csi       # just an example storage provider
    size: 1Gi
  mysql:
    className: nfs-csi-nomap # just an example storage provider
    size: 1Gi

containers:
  server:
    image: ghcr.io/ansibleforms/ansibleforms:7.0.0
    resources:
      limits:
        cpu: "0.5"
        memory: 512Mi
      requests:
        cpu: "0.25"
        memory: 256Mi
  mysql:
    image: mysql:9.7
    resources:
      limits:
        cpu: "0.5"
        memory: 512Mi
      requests:
        cpu: "0.25"
        memory: 256Mi

services:
  server:
    type: ClusterIP # service is exposed with ingress
  mysql:
    type: ClusterIP

ingress:
  enabled: true # enable ingress
  className: traefik # the IngressClass of your ingress controller
  hostname: ansibleforms.example.com
  path: /
  pathType: Prefix
  tls:
    enabled: true
  annotations: null # drops the chart's default annotations, which are ingress-nginx ones
  issuer: letsencrypt-prod
  extraHosts: [] # ["other.example.com"]
  extraPaths: [] # [{ path: /api, serviceName: ansibleforms-server, servicePort: 80 }]
  extraAnnotations:
    cert-manager.io/cluster-issuer: letsencrypt-prod
```

### 3. Storage configuration: dynamic provisioning vs static PVs

The chart supports two storage modes for both `server` and `mysql`:

1. **Dynamic provisioning (default)** – uses a Kubernetes StorageClass to dynamically provision PVs.
2. **Static PVs** – binds to pre-created PersistentVolumes by name.

#### 3.1 Dynamic provisioning (recommended for Longhorn / NFS-CSI, etc.)

Dynamic provisioning is the default mode. You typically configure:

```yaml
storages:
  server:
    className: longhorn   # or any other existing StorageClass
    size: 5Gi
    static:
      enabled: false
  mysql:
    className: longhorn
    size: 5Gi
    static:
      enabled: false
```

- If `storages.<component>.className` is set, the PVC will use that StorageClass.
- If `className` is omitted, the cluster's **default StorageClass** (if any) will be used.
- `static.enabled: false` (default) means **no `volumeName` is set**, so the cluster can bind the PVC to dynamically provisioned PVs.

#### 3.2 Static PVs (pre-created PersistentVolumes)

If you prefer to manage your own PersistentVolumes (for example, an NFS export or a hostPath PV), you can pre-create a PV and then tell the chart to bind to it.

Example: pre-create a static PV for MySQL:

```yaml
apiVersion: v1
kind: PersistentVolume
metadata:
  name: ansibleforms-mysql-pv
spec:
  capacity:
    storage: 5Gi
  accessModes:
    - ReadWriteMany
  storageClassName: ""                     # empty for static binding
  persistentVolumeReclaimPolicy: Retain
  nfs:
    server: 10.0.0.10
    path: /exports/ansibleforms-mysql
```

Then configure the chart to use it:

```yaml
storages:
  mysql:
    size: 5Gi
    static:
      enabled: true
      volumeName: ansibleforms-mysql-pv    # must match the PV metadata.name
      storageClassName: ""                 # must match the PV storageClassName
```

When `static.enabled: true`:

- The PVC will include a `volumeName` (defaulting to `<release>-mysql-pv` / `<release>-server-pv` if `volumeName` is empty).
- The PVC will use `static.storageClassName` (or `""` if not provided).
- This binds the PVC directly to the specified pre-created PV.

You can configure the same pattern for the `server` volume:

```yaml
storages:
  server:
    size: 5Gi
    static:
      enabled: true
      volumeName: ansibleforms-server-pv
      storageClassName: ""
```

If you do **not** need static PVs, simply leave `static.enabled: false` and use the dynamic provisioning mode.

---

### 4. Using ConfigMaps for `config.yaml`, the form files, and `custom.js` (optional)

> **Deprecated from AnsibleForms 7.11.0:** `forms.configMap`. From 7.11.0 the roles, categories and
> constants are in files of their own, and `config.yaml` is no longer read in AnsibleForms 8. A
> `config.yaml` mounted from a ConfigMap is read only, so its keys cannot move out of it: they are read
> from it until 8.0, said in the log. Keep them in a git repository used for roles, categories and
> constants instead. `forms.extraFormsConfigMap` and `forms.customJs` are not concerned.

AnsibleForms 7 reads its base configuration (categories, roles and constants) from `config.yaml`, and the forms themselves only from the forms folder, `/app/dist/persistent/forms`, one or more forms per file. A `forms:` section inside `config.yaml` is an error in 7. It also supports a `custom.js` file with custom functions, loaded from `/app/dist/src/functions/custom.js`.

This chart provides optional values to mount those files from ConfigMaps:

```yaml
forms:
  configMap:
    enabled: true
    name: ansibleforms-config               # ConfigMap containing config.yaml
    key: config.yaml                        # key in the ConfigMap
    mountPath: /app/dist/persistent/config.yaml

  extraFormsConfigMap:
    enabled: true
    name: ansibleforms-forms-defs           # ConfigMap containing the form files
    mountPath: /app/dist/persistent/forms   # mounted as the forms folder

  customJs:
    enabled: true
    name: ansibleforms-custom-js            # ConfigMap containing custom.js
    key: custom.js                          # key in the ConfigMap
    mountPath: /app/dist/src/functions/custom.js
```

When any of the `enabled` flags are `false` (the default), the chart does not mount the corresponding ConfigMap.

A config file mounted from a ConfigMap is read-only, so the designer cannot save changes to it. Edit the ConfigMap instead, or keep the configuration in a git repository that AnsibleForms syncs.

#### 4.1 Example: base configuration (`config.yaml`)

The following ConfigMap provides `config.yaml`, which defines categories, roles and constants:

```yaml
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: ansibleforms-config
  namespace: ansibleforms
data:
  config.yaml: |
    categories:
      - name: Default
        icon: bars
      - name: Demo
        icon: heart
      - name: Maintenance
        icon: cogs
      - name: Internal
        icon: cogs
    roles:
      - name: admin
        groups:
          - local/admins
          - ldap/k8admins
      - name: demo
        groups:
          - local/demo
      - name: public
        groups: []
      - name: internal
        groups:
          - ldap/internal
    constants:
      AF_PLAYBOOKS: /app/dist/persistent/playbooks
```

With the `forms.configMap` values set as shown earlier, this file is mounted at `/app/dist/persistent/config.yaml`, the default location AnsibleForms reads it from.

#### 4.2 Example: the form files (`forms/*.yaml`)

You can keep each form definition in a separate YAML file within a second ConfigMap. Each key under `data:` becomes a file inside `/app/dist/persistent/forms/`:

```yaml
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: ansibleforms-forms-defs
  namespace: ansibleforms
data:
  awx-call-user_creation.yaml: |
    name: User Creation
    type: awx
    template: "jt-or_myawesomeor-create_user"
    roles:
      - internal
    categories:
      - Internal
    help: "Form to create FTP users"
    description: "Launch ftp user creation"
    fields:
      - name: survey_user
        label: Username
        type: text
        required: true
      - name: survey_password
        label: Password
        type: text
        required: true
      - name: survey_type
        label: Type
        type: enum
        values:
          - name: general
            value: general
          - name: av
            value: av
        required: true

  # more forms here, one per key:
  # otherform.yaml: |
  #   name: ...
  #   ...
```

#### 4.3 Example: `custom.js` for client-side customization

To inject a `custom.js` file into AnsibleForms, create a ConfigMap like:

```yaml
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: ansibleforms-custom-js
  namespace: ansibleforms
data:
  custom.js: |
    // Example custom JavaScript for AnsibleForms
    window.afCustom = window.afCustom || {};
    window.afCustom.onFormLoad = function (form) {
      console.log("Form loaded:", form.name);
    };
```

With `forms.customJs.enabled: true` and the values shown above, this file will be mounted at `/app/dist/src/functions/custom.js`, matching the location described in the AnsibleForms documentation.

### 5. Install the Chart

Depending on your environment, choose an existing namespace or choose to create a new one.

```bash
helm install ansibleforms ./helm-charts/charts/ansibleforms -f ./my_values.yaml -n ansibleforms --create-namespace
```

### 6b. Letting the chart make up the credentials

`secrets.generate: true` invents whatever you have not supplied, on the first
install, and reads it back on every upgrade afterwards so it never changes:

```bash
helm upgrade --install ansibleforms ansibleforms/ansibleforms \
  --namespace ansibleforms --create-namespace \
  --set secrets.generate=true

kubectl -n ansibleforms get secret ansibleforms-secrets \
  -o jsonpath='{.data.ADMIN_PASSWORD}' | base64 -d
```

**This does not work with Argo CD or Flux, and the chart will tell you so.**
Both render with `helm template`, where there is no cluster to read, and the
chart would mint a different secret every time. `ENCRYPTION_SECRET` is not a
password you can reset: it is the key AnsibleForms encrypts stored credentials
with, `aes-256-ctr` does not authenticate, and decrypting with the wrong key
returns rubbish instead of raising anything. For GitOps use
`secrets.existingSecret` as described just above; that is what External Secrets
with Vault, Sealed Secrets and SOPS are for, and the chart never touches a
Secret it did not create.

The generated Secret is annotated `helm.sh/resource-policy: keep` (`keepOnUninstall`),
so `helm uninstall` leaves it behind and a reinstall picks the same key back up.
Delete it by hand when you really do mean to start over (see
[Uninstalling](#uninstalling)). It exists nowhere else: back it up.

`ENCRYPTION_SECRET` is generated at exactly 32 characters, which is what
AnsibleForms uses as an aes-256 key. Shorter and it pads the rest with a
constant from its own source code, so a ten character secret is ten characters
of secret and twenty-two of public knowledge. Longer and the remainder is cut
off. The chart says so after an install if yours is not 32.

### 6. Credentials from a Secret you already manage

By default the chart builds a Secret named `<release>-secrets` out of the
passwords in your values file. Point `secrets.existingSecret` at a Secret you
manage instead and the chart creates none, which is what you want with External
Secrets, Sealed Secrets, SOPS or a Vault sidecar:

```yaml
secrets:
  existingSecret: ansibleforms-credentials
```

The Secret has to carry these five keys:

| Key | |
|---|---|
| `DB_USER` | database user |
| `DB_PASSWORD` | database password (the bundled MySQL's root has [its own](#6d-mysqls-root)) |
| `ENCRYPTION_SECRET` | encrypts credentials stored inside AnsibleForms |
| `ADMIN_USERNAME` | local admin account |
| `ADMIN_PASSWORD` | local admin password |

With this set you can drop `applications.mysql.password` and the sensitive
entries under `applications.server.env` from your values entirely.

Worth knowing if you manage that Secret yourself: the name the chart generates
is `<release>-secrets`, which is very often the same name people give theirs. If
you do not set `existingSecret`, the chart will happily create its own Secret
under that name and overwrite yours on the next sync. It does at least refuse
to write the placeholder passwords from `values.yaml` into it.

### 6c. The database user

`applications.mysql.user` is the user AnsibleForms connects with. Left empty, the chart
reads it back from the release's Secret, so an upgrade keeps it: a release installed by chart
6.x connects as root, and its MySQL data directory has no other user. A new install with the
bundled MySQL gets `ansibleforms`, which MySQL creates with rights on the AnsibleForms schema
only, and a database of your own gets root.

Argo CD and Flux render with `helm template`, where there is no Secret to read back. With the
bundled MySQL the chart then refuses an empty user rather than guess one the data directory
may not have, so set it: `root` to keep a 6.x release as it is, `ansibleforms` on a new
install. With `secrets.existingSecret`, give the `DB_USER` that Secret holds.

### 6d. MySQL's root

On a new install the bundled MySQL's root signs in from inside its pod only, with a password of
its own. The chart generates it once into the `<release>-keys` Secret, also with
`secrets.existingSecret`, and keeps it across upgrades. In the pod it is in `MYSQL_ROOT_PASSWORD`:

```bash
kubectl -n <namespace> exec -it deploy/<release>-mysql -- \
  sh -c 'mysql -h 127.0.0.1 --protocol=TCP -uroot -p"$MYSQL_ROOT_PASSWORD"'
```

To choose it, set `applications.mysql.rootPassword`, or `containers.mysql.existingRootSecret` to a
Secret of yours with the key `MYSQL_ROOT_PASSWORD`. MySQL takes it on its first start only: to change
it later, change it in MySQL too.

**With Argo CD or Flux** set one of the two on a new install: they render without a cluster to read, so
the chart generates none and root gets `DB_PASSWORD`, still from inside the pod only. Moving a release
from `helm` to one of them, give the password its `<release>-keys` Secret holds.

**With `applications.mysql.user: root`** the app needs root from another pod, so root keeps signing in
from any host with `DB_PASSWORD`.

#### Closing root on an existing install

Installs made by a chart up to 7.13.0 also have a root that signs in from any host with the app's
password. MySQL reads these settings on an empty data directory only, so an upgrade changes nothing
there and the app goes on working. To close it, take a backup, then:

1. Look at which user the app connects as:

   ```bash
   kubectl -n <namespace> exec deploy/<release>-server -c server -- printenv DB_USER
   ```

2. Open MySQL as root with the command above. **Only if the app connects as root**, give it a user of
   its own first, with the password it uses today (`DB_PASSWORD`):

   ```sql
   CREATE USER 'ansibleforms'@'%' IDENTIFIED BY '<DB_PASSWORD>';
   GRANT ALL PRIVILEGES ON AnsibleForms.* TO 'ansibleforms'@'%';
   ```

   Set `applications.mysql.user: ansibleforms` (and `DB_USER` in your Secret, with
   `secrets.existingSecret`, then `kubectl rollout restart` the server), upgrade the release, and check
   that you can sign in to the app and that step 1 now says `ansibleforms`.

3. Open MySQL as root again. The list shows a root for `%` and one for `localhost`. Make the first one
   sign in from inside the pod only, then give both a password of their own:

   ```sql
   SELECT user, host FROM mysql.user WHERE user = 'root';
   RENAME USER 'root'@'%' TO 'root'@'127.0.0.1';
   ALTER USER 'root'@'localhost' IDENTIFIED BY '<new root password>',
     'root'@'127.0.0.1' IDENTIFIED BY '<new root password>';
   ```

4. Set `applications.mysql.rootPassword` to the new password (or `containers.mysql.existingRootSecret`)
   and upgrade the release, so `MYSQL_ROOT_PASSWORD` in the pod is right again.

### 7. Using a database the chart does not manage

Set `mysql.enabled: false` and no MySQL Deployment, Service, PVC or ConfigMap is
created. Point AnsibleForms at your own server:

```yaml
mysql:
  enabled: false

applications:
  mysql:
    host: mysql.databases.svc.cluster.local
    port: "3306"
    user: ansibleforms
    password: ...   # or supply it through secrets.existingSecret
```

**No schema to apply.** AnsibleForms 7 creates its schema when it finds the
database empty, so a fresh server needs nothing beforehand. The user it connects
with needs the rights to create tables there, and to create the `AnsibleForms`
database too if it does not exist yet. On a database that already holds an
AnsibleForms schema, from 6.x for example, it migrates that schema forward
instead. Set `ALLOW_SCHEMA_CREATION: 0` under `applications.server.env` to stop
it from ever creating a schema on its own.

**Disabling MySQL on a release that already runs it leaves its PVC behind**, no longer part of
the release, as [Uninstalling](#uninstalling) does. With `keepOnUninstall: false` it deletes the
PVC, and with a reclaim policy of `Delete` the data goes with it. Take a dump first.

### 8. Serving HTTPS behind an ingress

`applications.server.env.HTTPS: 1` makes AnsibleForms terminate TLS itself, and
the container, its Service and its probes all move to 443. The Ingress follows
automatically, because it refers to the Service port by name rather than by
number.

What does not follow automatically is your ingress controller: it still has to
be told to speak TLS to the backend instead of plain HTTP, and the certificate
AnsibleForms serves is self-signed. Use your ingress controller's way to send
HTTPS to the backend and to skip verifying its certificate. Some controllers
read it from the Ingress, which takes `ingress.extraAnnotations`, and others
from the Service, which takes `services.server.annotations`.

Traefik, for example, reads its `service.*` settings from the **Service**, not
from the Ingress, so they go under `services.server.annotations`. Skipping
verification needs a `ServersTransport` object, which the chart does not create.
CI routes the application through Traefik with exactly this setup:

```yaml
services:
  server:
    annotations:
      traefik.ingress.kubernetes.io/service.serversscheme: https
      traefik.ingress.kubernetes.io/service.serverstransport: myns-insecure@kubernetescrd
```

```yaml
apiVersion: traefik.io/v1alpha1
kind: ServersTransport
metadata:
  name: insecure
  namespace: myns
spec:
  insecureSkipVerify: true
```

Leave `HTTPS: 0` if you would rather have the ingress controller terminate TLS
and talk plain HTTP inside the cluster, which is what most people want.

### 9. Client addresses behind the ingress

Behind the Ingress every connection reaches AnsibleForms from the ingress controller. Without
being told so, the app takes the controller's address for every user: the audit trail names
the controller, and the per-address sign-in limits, `LOGIN_MAX_FAILURES_PER_IP` and
`AUTH_RATE_LIMIT`, count everybody as one client and hold back every user at once.

So with `ingress.enabled` and the server Service a `ClusterIP` (the defaults), the chart sets
`TRUST_PROXY=1`. The app then reads the client's address from the `X-Forwarded-For` entry the
controller adds, which a client cannot choose. One hop is one controller; set it yourself
under `applications.server.env` when that is not your setup:

```yaml
applications:
  server:
    env:
      TRUST_PROXY: 2             # a load balancer that adds its own entry, then the controller
      # TRUST_PROXY: 10.0.0.0/8  # or the proxies' addresses and ranges
      # TRUST_PROXY: 0           # or off: the connection's address is recorded
```

With a `NodePort` or `LoadBalancer` Service, clients can reach the app without passing the
controller and could send any `X-Forwarded-For` they like, so the chart sets nothing there.
Name the controller's addresses in `TRUST_PROXY` yourself, and avoid `true`, which trusts any client.

### 10. Uploads behind the ingress

The app takes files up to 10 GB (`UPLOAD_MAX_GB`), but an ingress controller may have a lower limit of
its own and answer `413 Request Entity Too Large`. For ingress-nginx, which stops at 1 MB, the chart sets
`nginx.ingress.kubernetes.io/proxy-body-size: 10g`. When you raise `UPLOAD_MAX_GB`, raise it too:

```yaml
applications:
  server:
    env:
      UPLOAD_MAX_GB: 20
ingress:
  extraAnnotations:
    nginx.ingress.kubernetes.io/proxy-body-size: 20g
```

With `ingress.annotations: null` or another controller, look up its own setting for the size of a request.

## Sessions across restarts

AnsibleForms signs its sessions with `ACCESS_TOKEN_SECRET`. The chart generates one on the
first install into the `<release>-keys` Secret and keeps it across upgrades, so a restarted
pod no longer signs everybody out. To choose it yourself, set
`applications.server.env.ACCESS_TOKEN_SECRET`, or take it from a Secret of your own with an
`ACCESS_TOKEN_SECRET` entry in `containers.server.extraEnv`; the chart then generates none.
Changing it ends every session.

Generating it needs the cluster, to read back what was generated before. Argo CD and Flux
render with `helm template`, where there is none, so the chart refuses to generate it there
and says which value to set, as it does for `secrets.generate`.

## Running playbooks: the runner

AnsibleForms 7 runs no playbook in the app: every playbook runs on a runner. The chart runs
one as a second container in the server pod, by default the
[Runner written in Go](https://github.com/ansibleforms/runner), which runs each job in a pod of
its own from the runtime environment `ghcr.io/ansibleforms/ansibleforms-rte-full` (see [A pod per job](#a-pod-per-job)).
The app dials it on `127.0.0.1:8000` and keeps one WebSocket open (`RTE_MODE=inbound`): the
job, its files, its output and its events go through it, so the runner gets no database settings
and no encryption key. No Service publishes that port, but it listens on the pod's address
like any container, so other pods can reach it there: its socket needs the token, `/live` and
`/ready` answer anybody, and `/metrics` answers only with `METRICS_TOKEN`.
`networkPolicy.server` keeps other pods to the app's port.

The chart also registers it for you. A config seed creates an AnsibleForms credential with the
token and the address, and a runner named `rte`, type AnsibleForms, mode inbound, signing in with it and
ticked as the default, so a playbook form runs on it without any setup. The seed re-applies
it on every start, which is why the runner is read-only under Connections > Runners.

```yaml
applications:
  rte:
    token: ""                 # empty: generated once into <release>-keys and kept
    env:
      PROCESS_MAX_BUFFER: 104857600   # ANSIBLE_PATH stays under applications.server.env
containers:
  rte:
    enabled: true
    image: ghcr.io/ansibleforms/ansibleforms-rte-full:7    # the image the jobs run in
    runnerName: rte
    podPerJob:
      enabled: true                                          # false: the Node runner
      image: ghcr.io/ansibleforms/ansibleforms-rte-runner:7
      mounts: []
```

The RTE image holds what your playbooks need: ansible, the Python libraries and the
collections. When yours need more, or less, build your own on one of the published layers,
`ansibleforms-rte-full` or the smaller `ansibleforms-rte-core`, adding
`RUN ansible-galaxy collection install ...` or `RUN pip install ...`. The
[ansibleforms/rte examples](https://github.com/ansibleforms/rte/tree/main/examples) have Dockerfiles to start from. Point `containers.rte.image` at it. Keep its release on the app's, or on one with the same
runner contract: Test connection under Connections > Runners shows both.

**The token.** The app signs in to the runner's socket with it, and the runner takes no job
without it. Left empty, the chart generates one on the first install and keeps it across
upgrades. Argo CD and Flux render with `helm template`, where the chart cannot read it back,
and a token generated on every sync would let the two containers drift apart: after one of
them restarts, the app's socket is refused with a 401 and no job runs. So there the chart
refuses to generate it: set `applications.rte.token`, or point
`containers.rte.existingTokenSecret` at a Secret you manage.

With `containers.rte.seedRunner: false`, or a config seed of your own, add the runner
yourself: in your seed, or under Connections > Runners with an AnsibleForms credential holding
`http://127.0.0.1:<port>` and the token. The chart's NOTES show both.

**A config seed of your own.** The app reads one seed, from `CONFIG_SEED_PATH`. When you set
it, the chart leaves the seed to you and passes the token to the app as `RTE_TOKEN`. The runner
does not add itself, so declare it in your seed, with names of your choice:

```yaml
credentials:
  items:
    - name: rte
      credential_type: rte
      url: http://127.0.0.1:8000
      password: ${RTE_TOKEN}
runners:
  items:
    - name: rte
      type: rte
      rte_mode: inbound
      credential: rte
      is_default: true
```

**Without the runner.** `containers.rte.enabled: false` leaves it out, for a runner you run
elsewhere or for AWX, AAP or Ascender only. Add those runners under Connections > Runners.

### A pod per job

The runner's container is the Go Runner (`containers.rte.podPerJob.image`), and it runs no playbook
itself: each job gets a pod of its own in the release's namespace, from `containers.rte.image`
(its `RTE_IMAGE`), removed once the job ends. The app sends the job's files over the socket and
the Runner streams them to the job's pod, as AWX does with ansible-runner and receptor, so a job
starts from a clean container and needs no shared volume. The same goes for a
[Runner installed on its own](#installing-a-runner-on-its-own).

The chart adds what the Runner needs to make those pods: a ServiceAccount, `<release>-rte`
(unless `containers.server.serviceAccountName` names one), and a Role and RoleBinding on it:

| Resource | Verbs | What for |
|---|---|---|
| `pods` | create, get, list, patch, delete | Make a job's pod, follow it, stop it, remove it, read its own |
| `pods/log` | get | Read the job's lines |
| `pods/attach` | create, get | Write the job on the pod's stdin |
| `persistentvolumeclaims` | get | Read the access modes of the claims its mounts are on |

In the server pod only the runner's container gets the service account's token: the pod sets
`automountServiceAccountToken: false` and the chart mounts the token into the runner alone, so the
app, the half that faces the users, has no way to the Kubernetes API. The jobs' pods get no
token at all, take the release's `imagePullSecrets` (`RTE_IMAGE_PULL_SECRETS`) and ask for
`containers.rte.podPerJob.resources`; left empty, they ask for nothing and a LimitRange gives them
its defaults. From Runner 7.9.0 on they run as uid 1000 and meet the restricted Pod Security
Standard; a namespace that enforces it refuses them before.

**The volumes of the runner in the jobs.** A job's pod mounts no volume by default: its playbook
sees the files the job brings (the playbook, its repository, its inventory) and what its image
holds. `containers.rte.podPerJob.mounts` gives every job's pod a path of the runner's container, read
only unless `readWrite` (`RTE_JOB_MOUNTS`, from Runner 7.9.0 on), like AWX's paths to expose to
isolated jobs. The path is on one of its volumes: the app's, at `/app/dist/persistent` and
`/home/node/.ssh`, or a Secret or ConfigMap of `extraVolumes` mounted with
`containers.rte.extraVolumeMounts`:

```yaml
containers:
  rte:
    podPerJob:
      mounts:
        - path: /home/node/.ssh              # in the runner's container
          mountPath: /home/node/.ssh         # in each job's pod
        - path: /app/dist/persistent/vars
          mountPath: /vars
          readWrite: true
```

A claim that is only ReadWriteOnce, as `storages.server.accessMode` may be, pins every job's pod
to the node of the runner's pod by a required node affinity; ReadWriteMany lets them run on any node.

**Placing the jobs.** The jobs' pods take no scheduling from the runner's own pod
(`containers.server`): `containers.rte.podPerJob` has its own `nodeSelector`, `tolerations`,
`affinity`, `priorityClassName` and `resources`, passed to the Runner as `RTE_JOB_NODE_SELECTOR`,
`RTE_JOB_TOLERATIONS`, `RTE_JOB_AFFINITY`, `RTE_JOB_PRIORITY_CLASS_NAME` and `RTE_JOB_RESOURCES`,
read from Runner 7.10.0 on (an older Runner image ignores them). `resources` goes on the job's
container and on its `agent` init container, so a namespace whose ResourceQuota requires them
takes the pod. `nodeSelector` values are label values, so quote a number or a boolean (`'01'`,
`'true'`). With a ReadWriteOnce claim in `mounts`, the runner's node is added to each required
node term of `affinity`, so the pin still holds:

```yaml
containers:
  rte:
    podPerJob:
      nodeSelector:
        workload: jobs
      tolerations:
        - key: workload
          operator: Equal
          value: jobs
          effect: NoSchedule
      priorityClassName: ansible-jobs
      resources:
        requests:
          cpu: 250m
          memory: 512Mi
        limits:
          cpu: '2'
          memory: 2048Mi
```

**Jobs on a node just added.** A node a cluster autoscaler or Karpenter just added is Ready
before its kubelet's serving certificate is approved, and until then the API answers an attach to
a job's pod there with a 5xx. The Runner retries it, waiting 1 s at first and doubling the wait up
to `containers.rte.podPerJob.attachBackoffSeconds` (2 by default), for
`containers.rte.podPerJob.attachRetrySeconds` at most (120 by default; 0: no retry), while the
job's container runs. They are passed as `RTE_JOB_ATTACH_RETRY_SECONDS` and
`RTE_JOB_ATTACH_BACKOFF_SECONDS`, read from Runner 7.11.0 on; left empty, the Runner's defaults
apply. Raise `attachRetrySeconds` where certificates take longer than that to be approved:

```yaml
containers:
  rte:
    podPerJob:
      attachRetrySeconds: 300
      attachBackoffSeconds: 5
```

**The Node runner.** `containers.rte.podPerJob.enabled: false` runs the Node runner
(`containers.rte.image` itself) exactly as before: every job runs in the runner's container, which
shares the app's volume and so sees the same playbooks, repositories, uploads and SSH key, and
the chart renders no ServiceAccount, Role or RoleBinding.

**Upgrading from a chart that ran the Node runner.** The jobs now run in pods of their own,
sent their files, instead of in the runner's container on the app's volume. A playbook that read
files from that volume outside its repository, such as the app's SSH key at `/home/node/.ssh`
or vars files under `/app/dist/persistent`, needs them in its repository or its image, as the
form's credentials, or listed in `containers.rte.podPerJob.mounts`. To keep the Node runner,
set `containers.rte.podPerJob.enabled: false` before upgrading.

## Installing a Runner on its own

With `runner.enabled` the chart installs only a runner that dials an AnsibleForms
app installed elsewhere: another namespace, another cluster, a VM. It keeps one WebSocket
open to the app (`RTE_MODE=outbound`), and the app sends it each job, with the job's files,
over that socket. It needs no database, no encryption key and no inbound port, only its way
out to the app's address, so it fits a network zone the app cannot reach into.

```bash
helm install runner1 ansibleforms/ansibleforms \
  --namespace runners --create-namespace \
  --set runner.enabled=true \
  --set runner.appUrl=https://forms.example.com \
  --set runner.name=zone-a \
  --set runner.joinToken=afj_...
```

| Value | What it does |
|-------|--------------|
| `runner.enabled` | Installs only the Runner: no app, no MySQL, no Service, no Ingress |
| `runner.appUrl` | The app's address as people open it, with its `BASE_URL` if any. Required |
| `runner.name` | The runner name it joins as (`RTE_NAME`). Empty: the release name |
| `runner.joinToken` | A join token made with the app's API, read on the first start to be approved at once |
| `runner.appTlsVerify` | `false` accepts the app's self-signed certificate (`APP_TLS_VERIFY=0`) |
| `containers.rte.podPerJob.enabled` | `true` (the default) runs the Go Runner, a pod per job; `false` the Node runner |

It renders one Deployment, `<release>-rte` (one replica, Recreate), a PVC for its spool and
job files, `<release>-rte-pvc`, sized and classed by `storages.server`, and the
`<release>-keys` Secret with its `RTE_TOKEN` and the join token, and with the Go Runner its
ServiceAccount, Role and RoleBinding. The token is generated once
and kept across upgrades as for the runner in the server pod, or read from
`containers.rte.existingTokenSecret`. Under `helm template`, Argo CD or Flux set
`applications.rte.token` or that Secret, as the chart asks. The container takes its image,
resources, probes and extras from `containers.rte`, its environment from
`applications.rte.env` (`HTTPS_PROXY`, `NO_PROXY`, `NODE_EXTRA_CA_CERTS`, `RTE_MAX_JOBS`),
and the pod its scheduling and security context from `containers.server`. The jobs' pods take
theirs from `containers.rte.podPerJob` (see [A pod per job](#a-pod-per-job)).

**A pod per job.** By default the pod runs the [Runner written in Go](https://github.com/ansibleforms/runner)
(`containers.rte.podPerJob.image`), as the server pod does: it runs each job in a pod of its own,
in the release's namespace, from `containers.rte.image`, with the ServiceAccount, Role and
RoleBinding described in [A pod per job](#a-pod-per-job). Its own pod keeps only its spool and its
cache of the jobs' files. `containers.rte.podPerJob.mounts` gives the jobs paths of its volumes,
its claim at `/app/dist/persistent` or a Secret or ConfigMap of `extraVolumes`, and
`containers.rte.podPerJob.enabled: false` runs the Node runner instead, every job in its pod.

**What a pod per job gives.** Every job starts from a clean container, and from AnsibleForms 7.9.0
a form can name the image its jobs run in (`executionEnvironment`). A job's pod mounts no volume
unless `mounts` lists one: its playbook sees the files the job brings and what its image holds.
Keep an SSH key or vars files in the image, give them as the form's credentials, or mount them.

**Approval.** Without a join token the runner asks to join and waits: approve it under
Connections > Runners, where the bell in the header counts the runners waiting. Its log
shows the token's fingerprint to compare before approving. For an unattended install make a
single-use join token first with the app's API, `POST /api/v2/runner/jointoken` with
`maxUses: 1`, and pass it as `runner.joinToken`. Once approved the
runner signs in with its own `RTE_TOKEN`, which the app keeps: keep the `<release>-keys`
Secret with it, since a new token is refused until an admin approves the runner again.

**Checking it.** `kubectl logs deploy/<release>-rte` says `dialing the app at ...` and then
`connected to the app`, and the pod turns Ready once the app has welcomed it. Connections >
Runners lists it as type AnsibleForms, mode outbound, connected while its socket is open; forms run
on it with `runner: <name>`. `helm test` checks the app at `runner.appUrl` answers from the
runner's namespace. With `networkPolicy.enabled` nothing may connect to the runner, and its
way out is left open. On the app's side, a `networkPolicy.server` has to let it in.

## Installing a builder on its own

With `builder.enabled` the chart installs only the [RTE builder](https://github.com/ansibleforms/builder),
which builds the RTE images an AnsibleForms app's Designer defines and pushes them to their registry.
It dials the app as a Runner in runner mode does and keeps one WebSocket open to it; the app hands it
each build as a job. It needs no database, no encryption key and no inbound port, only its way out to
the app's address and to the registries. The app lists builders under Connections > Builders from
AnsibleForms 7.9.0 on.

```bash
kubectl create namespace builders
kubectl label namespace builders pod-security.kubernetes.io/enforce=privileged
helm install builder1 ansibleforms/ansibleforms \
  --namespace builders \
  --set builder.enabled=true \
  --set builder.appUrl=https://forms.example.com \
  --set builder.joinToken=afj_...
```

| Value | What it does |
|-------|--------------|
| `builder.enabled` | Installs only the builder: no app, no MySQL, no runner, no Service, no Ingress |
| `builder.appUrl` | The app's address as people open it, with its `BASE_URL` if any (`CONTROLLER_URL`). Required |
| `builder.name` | The builder name it joins as (`RTE_NAME`). Empty: the release name |
| `builder.joinToken` | A join token made with the app's API, read on the first start to be approved at once |
| `builder.appTlsVerify` | `false` accepts the app's self-signed certificate (`CONTROLLER_TLS_VERIFY=0`) |
| `builder.token` | Its own token, 16 characters or more. Empty: generated once and kept |
| `builder.buildkitHost` | Another BuildKit to build with (`BUILDKIT_HOST`). Empty: its own rootless buildkitd |
| `builder.storage` | The size, class and access mode of its volume: 50Gi, the default class, ReadWriteOnce |

It renders one Deployment, `<release>-builder` (one replica, Recreate), a PVC at `/home/node/work`
for its spool, its builds' files and its buildkitd's cache, `<release>-builder-pvc`, and the
`<release>-keys` Secret with its `RTE_TOKEN` and the join token. The token is generated once and kept
across upgrades as a Runner's is, or read from `builder.existingTokenSecret`; under `helm template`,
Argo CD or Flux set `builder.token` or that Secret, as the chart asks. `builder.env` takes its
environment (`HTTPS_PROXY`, `NO_PROXY`, `NODE_EXTRA_CA_CERTS`, `LOG_LEVEL`, and `BUILDER_MAX_JOBS`,
how many builds it runs at once, 1 by default: raise `builder.resources` with it), and
`builder.image`, `builder.resources` and the pod's scheduling are its own values too. `runner.enabled` and
`builder.enabled` are refused together: install a Runner and a builder as two releases.

**Pod Security.** The builder builds with a rootless buildkitd of its own, which makes the user
namespaces it builds in. The default seccomp profile and the runtime's AppArmor profile refuse that,
and newuidmap and newgidmap map its ids with file capabilities. So its pod runs as uid 1000, never
root and never privileged, but with these settings, each one needed:

| Setting | Why |
|---------|-----|
| `seccompProfile: Unconfined` (pod) | RuntimeDefault refuses the user namespace rootlesskit makes |
| `appArmorProfile: Unconfined` (pod) | The runtime's AppArmor profile refuses its mounts, on nodes with AppArmor |
| `allowPrivilegeEscalation: true` | newuidmap and newgidmap get their file capabilities only with it |
| `capabilities: drop ALL, add SETUID SETGID` | The two capabilities of those file capabilities, no other |

Both Unconfined profiles break the **baseline** Pod Security Standard, and so **restricted** too,
which also forbids the privilege escalation and the two capabilities. Only a namespace at
**privileged** admits the pod, hence the label above; elsewhere its ReplicaSet reports `violates
PodSecurity` and no pod starts. The `appArmorProfile` field needs Kubernetes 1.30 or later. Nodes on
Ubuntu 23.10 or later also restrict unprivileged user namespaces through AppArmor: set
`kernel.apparmor_restrict_unprivileged_userns=0` on the nodes that run the builder. With
`builder.buildkitHost` naming a BuildKit it reaches instead, the builder starts no buildkitd and its pod
runs as restricted asks: RuntimeDefault, no privilege escalation, every capability dropped.

**Approval.** Without a join token the builder asks to join and waits: approve it under Connections >
Builders. For an unattended install make a single-use join token with the app's API,
`POST /api/v2/runner/jointoken` with `maxUses: 1`, and pass it as `builder.joinToken`. Once approved it
signs in with its own `RTE_TOKEN`, which the app keeps: keep the `<release>-keys` Secret with it.

**Checking it.** `kubectl logs deploy/<release>-builder` says `dialing the controller at ...`, and the
pod turns Ready once the app has welcomed it. `helm test` checks the app at `builder.appUrl` answers
from the builder's namespace. With `networkPolicy.enabled` nothing may connect to the builder, and its
way out is left open.

## Upgrading the bundled MySQL

The chart runs MySQL 9.7, the LTS that follows 8.4. A release on 8.4 upgrades in place when the new chart restarts its
MySQL pod, as MySQL supports moving to the next LTS; do these steps first, while it still runs 8.4.

1. Back up the database, as before any upgrade.
2. List the users still signing in with `mysql_native_password`, which MySQL 9 no longer has, and move each of them to
   `caching_sha2_password` with its own password (`kubectl get deploy` names the MySQL one):

   ```bash
   kubectl exec deploy/<mysql deployment> -- mysql -uroot -p -e "SELECT user, host FROM mysql.user WHERE plugin='mysql_native_password';"
   kubectl exec deploy/<mysql deployment> -- mysql -uroot -p -e "ALTER USER '<user>'@'<host>' IDENTIFIED WITH caching_sha2_password BY '<its password>';"
   ```

3. Take `mysql_native_password=ON` out of `mysql.config` if you added it: MySQL 9 refuses to start with it.
4. Upgrade the release. To stay on 8.4 for now, set `containers.mysql.image: mysql:8.4` in your values.

## Tuning the bundled MySQL

`mysql.config` is the `my.cnf` the chart mounts. It defaults to a bare
`[mysqld]` header, which is what the chart has always mounted:

```yaml
mysql:
  enabled: true
  config: |
    [mysqld]
    max_allowed_packet = 64M
    character-set-server = utf8mb4
    collation-server = utf8mb4_unicode_ci
    innodb_buffer_pool_size = 512M
```

It is mounted over `/etc/mysql/my.cnf`, which replaces the file the image ships
rather than adding to it. On the official image that file is little more than an
`!includedir` pointing at `/etc/mysql/conf.d`, so what you give up is the
ability to drop extra files in there, not any tuning of its own.

Changing it does not restart the pod by itself. A ConfigMap update is picked up
on the next restart, so roll the Deployment yourself or put a checksum in
`containers.mysql.podAnnotations` and let Helm do it.

One consequence worth knowing about if you ever open a shell in the MySQL pod:
because the image's own `my.cnf` is replaced, the socket path the `mysql` client
looks for and the one the server opens do not necessarily agree, and which way
it falls depends on the image underneath. Connect over TCP and it is the same
every time, which is how AnsibleForms connects and how the probes check:

```bash
kubectl exec deploy/<mysql deployment> -- \
  sh -c 'mysql -h 127.0.0.1 --protocol=TCP -uroot -p"$MYSQL_ROOT_PASSWORD" -e "SHOW DATABASES;"'
```

### Health checks

MySQL gets a startup, a readiness and a liveness probe, all running
`mysqladmin ping`, all configurable under `containers.mysql`:

```yaml
containers:
  mysql:
    startup:
      enabled: true
      failureThreshold: 30   # x periodSeconds is the budget for a first boot
    readiness:
      enabled: true
    liveness:
      # Set to false if you would rather nothing ever restarted the database
      enabled: true
```

The liveness probe is deliberately slack, 90 seconds of silence before it acts,
because restarting a database that was merely busy is worse than leaving it
alone. The startup probe holds the other two back while the data directory is
created and the init script runs.

The probe needs no credentials, and that is on purpose. `mysqladmin ping` exits
0 as soon as the server answers, and it answers "access denied" long before it
would answer a query, so the root password never has to appear on a command
line where every `ps` in the container could read it. Replace the command with
`containers.mysql.probeCommand` if you want something else.

## Where the pods run

`nodeSelector`, `tolerations`, `affinity`, `topologySpreadConstraints` and
`priorityClassName` are available on both components and passed through exactly
as written, so anything Kubernetes accepts works. All empty by default. The Go
Runner's job pods take theirs from `containers.rte.podPerJob` instead (see
[A pod per job](#a-pod-per-job)).

```yaml
containers:
  server:
    nodeSelector:
      kubernetes.io/hostname: node-1
    tolerations:
      - key: workload
        operator: Equal
        value: apps
        effect: NoSchedule
    priorityClassName: high-priority
  mysql:
    # Usually the one that needs pinning, since it is the half owning a volume
    nodeSelector:
      kubernetes.io/hostname: node-1
    tolerations:
      - key: storage
        operator: Exists
        effect: NoSchedule
```

The chart creates no ServiceAccount and no PriorityClass. Name ones you manage
yourself with `containers.<component>.serviceAccountName` and
`priorityClassName`, otherwise the namespace's `default` ServiceAccount is used
and no priority class is set.

## Private registries

`imagePullSecrets` at the root covers both images:

```yaml
imagePullSecrets:
  - name: regcred
```

Override it per component when the two images live in different registries:

```yaml
containers:
  mysql:
    imagePullSecrets:
      - name: mysql-regcred
```

The Secrets have to exist in the release namespace already. The chart does not
create them:

```bash
kubectl -n <namespace> create secret docker-registry regcred \
  --docker-server=registry.example.com \
  --docker-username=... --docker-password=...
```

## Labelling everything

`commonLabels` and `commonAnnotations` go on every object the chart creates and
on both pods, for cost tags, ownership, Argo CD tracking, backup selectors and
so on:

```yaml
commonLabels:
  team: platform
  cost-center: "4711"

commonAnnotations:
  example.com/owner: platform@example.com
```

They deliberately never reach a Deployment's selector. A selector is immutable
once the Deployment exists, so a label added there could never be changed or
removed again, and an existing release would refuse to upgrade.

For labels on one pod only, use `containers.<component>.podLabels`, and
`podAnnotations` for annotations.

## Resource names

Everything the chart creates is named after the release:

| Resource | Name |
| --- | --- |
| Server Deployment, Service | `<release>-server` |
| MySQL Deployment, Service | `<release>-mysql` |
| MySQL ConfigMaps | `<release>-mysql-my-cnf`, `<release>-mysql-init` |
| Secret | `<release>-secrets` |
| PersistentVolumeClaims | `<release>-server-pvc`, `<release>-mysql-pvc` |
| Ingress | `<release>-ingress` |

Set `fullnameOverride` to use a different prefix, or `nameOverride` to change
the `app.kubernetes.io/name` label without touching the names.

To select the pods from outside the chart, use the component label rather than
the name label, which is the same for both:

```bash
kubectl logs -l app.kubernetes.io/component=server
kubectl logs -l app.kubernetes.io/component=database
```

## Configuration changes restart what reads them

A pod reads its configuration once, when it starts. Left at that, changing the
Secret would leave the running process with the environment it was given, and
changing `mysql.config` would not even reach the container: the file is mounted
with `subPath`, and subPath mounts are frozen at pod creation.

The chart writes a checksum of what it renders into the pod template, so a
change to either becomes an ordinary rollout. An upgrade that changes nothing
leaves the pods alone.

```yaml
rollOnChange:
  enabled: true    # the generated Secret and the MySQL my.cnf
  external: false  # an existingSecret, and the forms ConfigMaps
```

`external` is off by default because seeing those objects means reading them
from the cluster, and that returns nothing during `helm template`. Anything that
renders first and applies afterwards, Argo CD and Flux included, would get a
checksum that does not match the one an install produces. Turn it on if you run
Helm directly and want a `config.yaml` change to restart the server on the next
upgrade.

## Checking an install

The chart ships a `helm test`:

```bash
helm test ansibleforms --namespace ansibleforms --logs
```

```
Asking http://ansibleforms-server.ansibleforms.svc.cluster.local:80/ for the front page
  HTTP 200
  the page is AnsibleForms
Connecting to ansibleforms-mysql:3306
  the database accepts connections (curl exit 1)
OK
```

It checks both halves on purpose. The front page is static, so the server
answers 200 quite happily with a database it cannot reach behind it, which is
the failure people actually run into. The test pod runs with the same security
context as the rest of the chart, so it works where the restricted Pod Security
Standard is enforced. `tests.enabled: false` turns it off.

## Uninstalling

`helm uninstall` removes the release but leaves its data behind: every PersistentVolumeClaim the chart
made (MySQL's `<release>-mysql-pvc` and the server's `<release>-server-pvc`, a Runner's
`<release>-rte-pvc`, a builder's `<release>-builder-pvc`), the `<release>-keys` Secret, and the
`<release>-secrets` Secret when the chart generated it (`secrets.generate`).

```bash
helm uninstall ansibleforms --namespace ansibleforms
```

They carry `helm.sh/resource-policy: keep`, and keep the release's ownership annotations, so installing
the same release into the same namespace again takes them back as they are: the same database, the
same encryption key, and for a Runner or a builder the same `RTE_TOKEN` the app approved it with. Helm
honours the policy only when the chart's own templates carry it, which is why it is a value,
`keepOnUninstall` (on by default), and not something an uninstall can add. Set it to `false` before
installing and `helm uninstall` deletes them with the rest.

To delete what was kept, once you are sure the data can go:

```bash
kubectl delete pvc,secret -l app.kubernetes.io/instance=<release> -n <namespace>
```

Or delete the namespace, which takes everything in it. A volume whose StorageClass has the
`Retain` reclaim policy stays as a PersistentVolume after its claim goes: delete it with `kubectl
delete pv` if you mean to.

## Values are validated

`values.schema.json` is checked by Helm on every render and every install, so a
mistake fails before anything reaches the cluster:

```
Error: values don't meet the specifications of the schema(s)
- at '/storages/mysql/accessMode': value must be one of 'ReadWriteOnce',
  'ReadOnlyMany', 'ReadWriteMany', 'ReadWriteOncePod'
```

The top level is closed, so a misspelling there is caught rather than silently
ignored:

```
- at '': additional properties 'stroages' not allowed
```

That also catches `mysql_deployment.enabled`, the old name of `mysql.enabled`,
which otherwise leaves you believing the database is disabled while the chart
deploys it anyway.

Below the top level the schema only checks types and enumerations, and lets
unknown keys through, so a values file carrying somebody's own leftover keeps
working across an upgrade.

## Keeping the database to itself

`networkPolicy.enabled` puts a policy on the bundled MySQL so that nothing can
open a connection to it except the AnsibleForms server of the same release:

```yaml
networkPolicy:
  enabled: true
  # Anything else that needs in, a backup job for instance
  mysqlExtraFrom: []
  # A policy for the server too. `from` is required: an ingress rule with no
  # peers allows nothing, and would cut the server off from your ingress
  # controller, so the chart refuses to render it empty.
  server:
    enabled: false
    from:
      # The namespace your ingress controller runs in
      - namespaceSelector:
          matchLabels:
            kubernetes.io/metadata.name: traefik
```

Off by default, and not only out of caution: NetworkPolicy is enforced by the
CNI, and several common ones, Flannel among them, do not enforce it at all.
A policy nothing enforces is worse than no policy, because it looks like
protection in `kubectl get netpol` and is not. Check your CNI before turning
this on and believing it.

Egress is left alone. The server has to reach whatever your playbooks talk to,
and guessing that list would break more than it protects.

## Pod Security Standards

The chart installs as it is into a namespace enforcing the **restricted** Pod
Security Standard, which is the strictest of the three and the default on
several managed distributions:

```bash
kubectl create namespace ansibleforms
kubectl label namespace ansibleforms \
  pod-security.kubernetes.io/enforce=restricted \
  pod-security.kubernetes.io/enforce-version=latest
helm install ansibleforms ansibleforms/ansibleforms -n ansibleforms -f my_values.yaml
```

Both pods run as a pinned non-root user, the server as 1000 and MySQL as 999,
with `seccompProfile: RuntimeDefault`, every capability dropped and privilege
escalation refused. The server keeps `NET_BIND_SERVICE` and the
`net.ipv4.ip_unprivileged_port_start` sysctl, both of which restricted permits,
which is how it goes on listening on port 80 or 443.

The jobs' pods the Go Runner makes, [a pod per job](#a-pod-per-job), meet restricted from
Runner 7.9.0 on, the chart's default from 7.9.0: uid 1000, the same seccomp profile and no
capabilities. An older Runner's job pods are refused in such a namespace.

The RTE builder of [builder mode](#installing-a-builder-on-its-own) is the exception: its own
rootless buildkitd needs seccomp and AppArmor Unconfined, so its namespace has to be privileged,
unless `builder.buildkitHost` names another BuildKit.

There is no init container. Earlier versions shipped one that ran as **root**
purely to `chown` the server's volume;
`containers.server.podSecurityContext.fsGroup` asks the kubelet to do that
instead, which is cheaper and is the only form restricted accepts.

### If your storage ignores fsGroup

NFS with `root_squash` is the usual case. Clear both security contexts and put
the init container back:

```yaml
containers:
  server:
    podSecurityContext: null
    securityContext: null
    initContainers:
      - name: prepare-persistent-volume
        image: ghcr.io/ansibleforms/ansibleforms:7.0.0
        command: ["sh", "-c", "chown -R 1000:1000 /app/dist/persistent"]
        securityContext:
          runAsUser: 0
        volumeMounts:
          - name: server-persistent-storage
            mountPath: /app/dist/persistent
  mysql:
    podSecurityContext: null
    securityContext: null
```

`null`, not `{}`. Helm merges your values file over the chart's own, so an empty
map leaves the defaults exactly where they were. And the two contexts go
together: clearing only the pod one sends MySQL back to starting as root and
stepping down with `setgid`, which the container context still forbids, and it
CrashLoops with `setgid: Operation not permitted`. The chart refuses to render
that combination rather than let you find out the hard way.

## Security Best Practices

- Prefer `secrets.existingSecret` over putting passwords in a values file
- Use `--set` or `--set-file` to hide secrets
- On an install made by a chart up to 7.13.0, [close MySQL's root](#closing-root-on-an-existing-install)
- Consider using external secret management solutions (Vault, SOPS, etc.) for highly sensitive data

## Customization

### Basic 

- All environment variables can be set in `env:`.
- All resource limits, storage, and service types are configurable.
- Ingress can be enabled/disabled and fully customized.
- Storage can be backed by dynamic StorageClasses or static PVs as needed.
- The configuration (`config.yaml` and the form files in `forms/`) and `custom.js` can be managed via ConfigMaps as shown above.

### Extras 1. Define extra volumes (root level) that you want to mount to containers.
```
extraVolumes:
  # ------------------------------------------------------------------------------
  # ADD HERE EXTRA VOLUME MOUNTS (if needed) (e.g CUSTOM CA CONFIGMAP or SECRET)
  # ------------------------------------------------------------------------------
  - name: ca-certs-configmap
    configMap:
      name: ca-certs-configmap
            
```

### Extras 2. Define extra volumes mounts that will be available to the server pod
```
containers:
  server:
    extraVolumeMounts:
      # ------------------------------------------------------------------
      # ENABLE THIS FOR CUSTOM CA CERTS (Must create configmap manually!)
      # ------------------------------------------------------------------
      - name: ca-certs-configmap
        mountPath: /etc/custom-certs/custom-ca.crt
        subPath: custom-ca.crt
        readOnly: true
            
```
### Extras 3. Define one or more init containers (e.g for changing the ownership of the specified directory)
```
containers:
  server:
    initContainers:
      - name: prepare-persistent-volume
        image: ghcr.io/ansibleforms/ansibleforms:7.0.0
        imagePullPolicy: IfNotPresent
        # This command changes the ownership of the specified directory.
        command: ["sh", "-c", "chown -R 1000:1000 /app/dist/persistent"]
        securityContext:
          # The container must run as the root user to have permission to chown.
          runAsUser: 0
        volumeMounts:
          - name: server-persistent-storage
            mountPath: /app/dist/persistent
```
### Extras 4. Configure extra environment variables
```
applications:
  server:
    env:
    # ******** UNCOMMENT TO IGNORE PRIVATE CA CERTS ********
    # NODE_TLS_REJECT_UNAUTHORIZED: 0

    # ******** UNCOMMENT THIS FOR PRIVATE CA CERTS ********
    # NODE_EXTRA_CA_CERTS: /etc/custom-certs/custom-ca.crt
```


### Extras 5. Other possible settings (other applications)
```
applications:
  mysql:
    password: <ENTER_PASSWORD_HERE>
    user: ansibleforms
    # host: "mysql"   -> Setup custom mysql
    # port: "3306"    -> Setup custom mysql port
```


### Extras 5. Server Liveness and Readiness
#### Note: In case you face readiness issues or 503 Server errors after long api requests + big latency queries then increase the timeout value below.
```

containers:
  server:
    liveness:
      path: /api/v2/live      # relative to BASE_URL, which the chart puts in front
      initialDelaySeconds: 15
      periodSeconds: 15
      timeoutSeconds: 15
    readiness:
      path: /api/v2/ready     # 503 while the database or the schema is not there
      initialDelaySeconds: 15
      periodSeconds: 15
      timeoutSeconds: 15

```


## Notes

- Pods and Services are discoverable by their service name within the namespace.
  See [Resource names](#resource-names) for what those names are.
- For a full list of environment variables and their meanings, see the comments in `values.yaml` or visit the AnsibleForms documentation.
