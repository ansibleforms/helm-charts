# Changelog

## Unreleased

## 7.14.0

AnsibleForms 7.14.0.

### Changed

- **The default image is AnsibleForms 7.14.0**,
  `ghcr.io/ansibleforms/ansibleforms:7.14.0` (the RTE alike), and `appVersion` follows. See the
  [7.14.0 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/7.14.0).

### Security

- **The bundled MySQL's root signs in from its own pod only, on a new install.** It used to sign in
  from any host with the app's database password. It now has a password of its own, generated once
  into the `<release>-keys` Secret, or given in `applications.mysql.rootPassword` or
  `containers.mysql.existingRootSecret`. With Argo CD or Flux, set one of the two on a new install.
- **An existing install keeps its root as it is**, and the app goes on working: MySQL reads these
  settings on an empty data directory only. Close it by hand with the steps in
  [Closing root on an existing install](README.md#closing-root-on-an-existing-install).

### Fixed

- **Uploads above 1 MB behind ingress-nginx:** the Ingress has the annotation
  `nginx.ingress.kubernetes.io/proxy-body-size: 10g` by default, the app's own limit for a file. Without
  it ingress-nginx refused every request over 1 MB. A `proxy-body-size` in `ingress.extraAnnotations`
  wins. See [Uploads behind the ingress](README.md#10-uploads-behind-the-ingress).
- **The app under a subpath behind ingress-nginx:** the Ingress no longer has the annotation
  `nginx.ingress.kubernetes.io/rewrite-target: /` by default. With `ingress.path` and `BASE_URL` set
  to a subpath it sent every request to the app as `/`, which ended in a redirect loop. With the path
  `/` it did nothing.
- **`helm test` with `BASE_URL`** asks for the front page under it. It asked for `/`, which the app
  answers with a redirect, so the test failed on an app that works.
- **The steps for [upgrading from 6.x](#upgrading-from-6x)** fit the default runner, a pod per job:
  `ANSIBLE_PATH` stays under `applications.server.env`, and what the playbooks read elsewhere goes in
  `containers.rte.podPerJob.mounts`. They also cover the images and the bundled MySQL.

## 7.13.0

AnsibleForms 7.13.0.

### Changed

- **The default image is AnsibleForms 7.13.0**,
  `ghcr.io/ansibleforms/ansibleforms:7.13.0` (the RTE alike), and `appVersion` follows. See the
  [7.13.0 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/7.13.0).
- **The test pod's image is `curlimages/curl:8.24.0`** (`tests.image`).

## 7.12.0

AnsibleForms 7.12.0.

### Changed

- **The default image is AnsibleForms 7.12.0**,
  `ghcr.io/ansibleforms/ansibleforms:7.12.0` (the RTE alike), and `appVersion` follows. See the
  [7.12.0 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/7.12.0).

## 7.11.0

AnsibleForms 7.11.0.

### Changed

- **The default image is AnsibleForms 7.11.0**,
  `ghcr.io/ansibleforms/ansibleforms:7.11.0` (the RTE alike), and `appVersion` follows. See the
  [7.11.0 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/7.11.0).

### Added

- **Jobs on a node just added:** `containers.rte.podPerJob.attachRetrySeconds` and
  `attachBackoffSeconds` set how long the Go Runner retries attaching to a job's pod when the API
  answers with a 5xx, as it does on a node whose kubelet's serving certificate is not approved yet,
  and the longest wait between two tries (`RTE_JOB_ATTACH_RETRY_SECONDS`,
  `RTE_JOB_ATTACH_BACKOFF_SECONDS`, Runner 7.11.0; an older Runner image ignores them). Left empty,
  the Runner's defaults apply: 120 and 2 seconds; `attachRetrySeconds: 0` tries once, with no
  retry. See [A pod per job](README.md#a-pod-per-job).

### Deprecated

- **`forms.configMap`:** from AnsibleForms 7.11.0 the roles, categories and constants are in files of
  their own, and `config.yaml` is no longer read in AnsibleForms 8. A `config.yaml` mounted from a
  ConfigMap is read only, so its keys stay in it until then. Keep them in a repository used for them
  instead; the install notes say so while it is enabled. See [the ConfigMaps](README.md#4-using-configmaps-for-configyaml-the-form-files-and-customjs-optional).

## 7.10.0

AnsibleForms 7.10.0.

### Changed

- **The default image is AnsibleForms 7.10.0**,
  `ghcr.io/ansibleforms/ansibleforms:7.10.0` (the RTE alike), and `appVersion` follows. See the
  [7.10.0 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/7.10.0).

### Added

- **Placing the jobs' pods:** `containers.rte.podPerJob.nodeSelector`, `tolerations`, `affinity`,
  `priorityClassName` and `resources` set where the Go Runner's job pods run and what their
  containers ask for (`RTE_JOB_NODE_SELECTOR`, `RTE_JOB_TOLERATIONS`, `RTE_JOB_AFFINITY`,
  `RTE_JOB_PRIORITY_CLASS_NAME`, `RTE_JOB_RESOURCES`, Runner 7.10.0; an older Runner image ignores
  them). With a ReadWriteOnce mount, the runner's node is added to each required node term of
  `affinity`. See [A pod per job](README.md#a-pod-per-job).

## 7.9.0

AnsibleForms 7.9.0.

### Changed

- **The default image is AnsibleForms 7.9.0**,
  `ghcr.io/ansibleforms/ansibleforms:7.9.0` (the RTE alike), and `appVersion` follows. See the
  [7.9.0 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/7.9.0).
- **A pod per job, by default:** the RTE in the server pod and in runner mode is now the
  [RTE Runner written in Go](https://github.com/ansibleforms/runner), which runs each job in a pod
  of its own from `containers.rte.image` and streams it the job's files, as AWX does. The chart
  adds the ServiceAccount, Role and RoleBinding it needs; in the server pod only the RTE gets the
  token. See [A pod per job](README.md#a-pod-per-job).
- **Upgrading:** the jobs no longer run on the app's volume. A playbook that read files from it
  outside its repository (the SSH key at `/home/node/.ssh`, vars files) needs them in its
  repository or image, or in `containers.rte.podPerJob.mounts`, as do the shared roles and
  collections under `/app/dist/persistent/ansible`, which values.yaml shows how to mount. Set
  `containers.rte.podPerJob.enabled: false` to keep the RTE in Node.js exactly as before.

### Added

- **`helm uninstall` keeps the data:** every PVC the chart makes and the `<release>-keys` Secret are
  annotated `helm.sh/resource-policy: keep`, as the generated `<release>-secrets` already was, so a
  reinstall of the release picks up the same database, volumes and tokens. `keepOnUninstall: false`
  turns it off. See [Uninstalling](README.md#uninstalling).
- **Builder mode:** `builder.enabled` installs only the
  [RTE builder](https://github.com/ansibleforms/builder), which joins an app installed elsewhere and
  builds the Designer's RTE images. Its rootless BuildKit needs a namespace at the privileged Pod
  Security Standard. See [Installing a builder on its own](README.md#installing-a-builder-on-its-own).
- **The volumes of the RTE in the jobs:** `containers.rte.podPerJob.mounts` mounts paths of the
  RTE container's volumes into every job's pod (`RTE_JOB_MOUNTS`, Runner 7.9.0). A ReadWriteOnce
  claim pins the jobs' pods to the node of the RTE's pod.

### Fixed

- **Join tokens:** the values, the install notes and the README say a join token is made with the
  app's API (`POST /api/v2/runner/jointoken`), not under Connections > Runners.

## 7.8.0

AnsibleForms 7.8.0.

### Changed

- **The default image is AnsibleForms 7.8.0**,
  `ghcr.io/ansibleforms/ansibleforms:7.8.0` (the RTE alike), and `appVersion` follows. See the
  [7.8.0 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/7.8.0).

## 7.7.0

AnsibleForms 7.7.0.

### Changed

- **The default image is AnsibleForms 7.7.0**,
  `ghcr.io/ansibleforms/ansibleforms:7.7.0` (the RTE alike), and `appVersion` follows. See the
  [7.7.0 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/7.7.0).
- **The bundled MySQL is 9.7 LTS**, the LTS after 8.4: `containers.mysql.image` is `mysql:9.7`. A
  release on 8.4 upgrades in place; see [Upgrading the bundled MySQL](README.md#upgrading-the-bundled-mysql)
  first, or keep 8.4 by setting the image.

## 7.6.0

AnsibleForms 7.6.0.

### Changed

- **The default image is AnsibleForms 7.6.0**,
  `ghcr.io/ansibleforms/ansibleforms:7.6.0` (the RTE alike), and `appVersion` follows. See the
  [7.6.0 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/7.6.0).

## 7.5.0

AnsibleForms 7.5.0.

### Changed

- **The default image is AnsibleForms 7.5.0**,
  `ghcr.io/ansibleforms/ansibleforms:7.5.0` (the RTE alike), and `appVersion` follows. See the
  [7.5.0 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/7.5.0).

## 7.4.2

AnsibleForms 7.4.2.

### Changed

- **The default image is AnsibleForms 7.4.2**,
  `ghcr.io/ansibleforms/ansibleforms:7.4.2` (the RTE alike), and `appVersion` follows. See the
  [7.4.2 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/7.4.2).

## 7.4.1

AnsibleForms 7.4.1.

### Changed

- **The default image is AnsibleForms 7.4.1**,
  `ghcr.io/ansibleforms/ansibleforms:7.4.1` (the RTE alike), and `appVersion` follows. See the
  [7.4.1 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/7.4.1).

## 7.4.0

AnsibleForms 7.4.0.

### Changed

- **The default image is AnsibleForms 7.4.0**,
  `ghcr.io/ansibleforms/ansibleforms:7.4.0` (the RTE alike), and `appVersion` follows. See the
  [7.4.0 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/7.4.0).

## 7.3.0

AnsibleForms 7.3.0.

### Added

- **A Runner on its own, `runner.enabled`.** The chart installs only an RTE that dials an
  AnsibleForms app installed elsewhere (`RTE_MODE=outbound`, `runner.appUrl`) and joins it
  as `runner.name`, approved at once with `runner.joinToken` or by an admin under
  Connections > Runners. It renders the `<release>-rte` Deployment, its volume and its keys
  Secret, and no app, database, Service or Ingress. `runner.appTlsVerify: false` accepts the
  app's self-signed certificate.

### Changed

- **The default image is AnsibleForms 7.3.0**,
  `ghcr.io/ansibleforms/ansibleforms:7.3.0` (the RTE alike), and `appVersion` follows. See the
  [7.3.0 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/7.3.0).
- **The RTE gets no database credentials.** The app dials it on `127.0.0.1` and keeps one
  WebSocket open (`RTE_MODE=inbound`, AnsibleForms 7.3.0): the RTE container no longer gets
  `DB_HOST`, `DB_USER`, `DB_PASSWORD` or `ENCRYPTION_SECRET`, and takes the job's files from
  the shared volume (`RTE_FILES=local`). It no longer gets `RTE_URL` either: the seed holds
  the address, and the RTE has nothing to register.
- **The config seed declares an RTE credential** with the token and the address, and the
  runner signs in with it (`rte_mode: inbound`), as AnsibleForms 7.3.0 expects. Without the
  chart's seed, the RTE no longer adds itself as a runner: add it as the NOTES show.

## 7.2.0

AnsibleForms 7.2.0.

### Changed

- **The default image is AnsibleForms 7.2.0**,
  `ghcr.io/ansibleforms/ansibleforms:7.2.0` (the RTE alike), and `appVersion` follows. See the
  [7.2.0 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/7.2.0).

## 7.1.0

AnsibleForms 7.1.0.

### Changed

- **The default image is AnsibleForms 7.1.0**,
  `ghcr.io/ansibleforms/ansibleforms:7.1.0` (the RTE alike), and `appVersion` follows. See the
  [7.1.0 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/7.1.0).

## 7.0.3

AnsibleForms 7.0.3.

### Changed

- **The default image is AnsibleForms 7.0.3**,
  `ghcr.io/ansibleforms/ansibleforms:7.0.3` (the RTE alike), and `appVersion` follows. See the
  [7.0.3 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/7.0.3).

## 7.0.2

AnsibleForms 7.0.2.

### Changed

- **The default image is AnsibleForms 7.0.2**,
  `ghcr.io/ansibleforms/ansibleforms:7.0.2` (the RTE alike), and `appVersion` follows. See the
  [7.0.2 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/7.0.2).

## 7.0.0

AnsibleForms 7.

### Changed

- **The default image is AnsibleForms 7, `ghcr.io/ansibleforms/ansibleforms:7.0.0`**
  (`appVersion` follows). 7 removes everything 6.x marked as deprecated; read
  [Upgrading to 7](https://ansibleforms.com/upgrade-7) before you upgrade.
- **`forms.configMap` mounts `config.yaml` instead of `forms.yaml`.** The defaults are now
  `key: config.yaml` and `mountPath: /app/dist/persistent/config.yaml`. 7 reads
  categories, roles and constants from `config.yaml` and the forms only from the forms
  folder: ship them through `forms.extraFormsConfigMap`, one or more forms per key. A
  `forms:` section in `config.yaml` is an error in 7.
- **`ALLOW_ENV_EDIT: 0` is set by default.** The settings pages show every environment
  variable read-only instead of saving changes to a `.env` file on the volume, which would
  override these values on every restart. Set it to `1` under `applications.server.env` to
  allow edits again.
- **The chart's maintainer is the [ansibleforms](https://github.com/ansibleforms) organization**,
  as shown on Artifact Hub and by `helm show chart`.
- **A new install connects to the bundled MySQL as `ansibleforms`, not root.** With
  `applications.mysql.user` left empty, the bundled MySQL creates that user with rights on
  the AnsibleForms schema only, and root stays on localhost for the server's own
  administration. `helm upgrade` reads the user back from the release's Secret, so an
  existing release goes on connecting as root, and so does a database of your own
  (`mysql.enabled: false`) when no user is given. Set `applications.mysql.user: root` to
  choose root on a new install.
- **Rendered without a cluster, an empty `applications.mysql.user` is refused** when the
  chart deploys MySQL. `helm template`, and so Argo CD and Flux, cannot read the Secret
  back: the chart would have guessed `ansibleforms`, a user a 6.x data directory does not
  have. Set it: `root` to keep a 6.x release, `ansibleforms` on a new install.

- **The server probes ask the app's own endpoints**: `/api/v2/ready` for the startup and
  readiness probes, `/api/v2/live` for liveness, instead of `/`. Ready now means the database
  answers and the schema is complete. With `BASE_URL` set the chart puts it in front of the
  probe paths; a `path` of your own that already includes it has to drop it.
- **`containers.server.replicas` is 0 or 1**, and the schema refuses more: each server pod
  runs the whole app and its own RTE on one volume, and the chart does not split the roles.
  `0` now stops the server; it used to render as 1.

### Added

- **An RTE runs next to the app, in the server pod**, from
  `ghcr.io/ansibleforms/ansibleforms-rte-full:7.0.0`. AnsibleForms 7 runs no playbook itself; the
  RTE does. It shares the app's volume and is reached on `127.0.0.1`; no Service publishes
  its port. Settings are under `containers.rte`, and `containers.rte.enabled: false` leaves it out.
- **The RTE is registered as the default runner through a config seed**, a runner named `rte`
  that is read-only in the interface. The RTE gets the same address as `RTE_URL`, so it
  recognises that runner and adds no other. With `containers.rte.seedRunner: false` or a seed
  of your own (`CONFIG_SEED_PATH` set), the RTE adds itself as one runner, `127.0.0.1`, kept
  across restarts; add it to your seed with `token: ${RTE_TOKEN}` to name it yourself.
- **`applications.rte.token`**, the token the app and the RTE share. Left empty, the chart
  generates one into the `<release>-keys` Secret and keeps it across upgrades, or reads it
  from `containers.rte.existingTokenSecret`. Under `helm template` (Argo CD, Flux) it refuses
  to generate one, as `secrets.generate` does: a token made on every sync would leave the
  app and the RTE holding different ones after a restart, and every job refused.
- **The RTE has a startup and a liveness probe** on its `/ready` and `/live`, which need no
  token. The startup budget is 300 seconds, as long as the app's, since on a first install it
  waits for the app to create the schema.
- **`TRUST_PROXY=1` behind the Ingress.** With `ingress.enabled` and a `ClusterIP` Service,
  the app reads the client's address from the controller's `X-Forwarded-For` entry. Without
  it every user shared the controller's address, and the per-address sign-in limits of 7
  (`LOGIN_MAX_FAILURES_PER_IP`, `AUTH_RATE_LIMIT`) held back everybody at once. A
  `TRUST_PROXY` under `applications.server.env` wins.
- **`applications.rte.env`** for what the RTE reads rather than the app, such as `PROCESS_MAX_BUFFER`.
- **`ACCESS_TOKEN_SECRET` is set**, generated once into the `<release>-keys` Secret and kept
  across upgrades, so a pod restart no longer signs everybody out. Set
  `applications.server.env.ACCESS_TOKEN_SECRET`, or an entry in `containers.server.extraEnv`,
  to choose it; under `helm template` (Argo CD, Flux) it has to be set.

### Removed

- **`files/schema.sql`, and the schema in the bundled MySQL's init script.** AnsibleForms 7
  creates its schema on an empty database by itself, and migrates an existing one forward.
  A database you run yourself needs nothing applied beforehand any more.

### Upgrading from 6.x

1. Be on AnsibleForms 6.5 first (chart 6.5.x), and take a backup (**Settings > Backups**).
2. Follow [Upgrading to 7](https://ansibleforms.com/upgrade-7) while still on 6.5: rename
   `forms.yaml` to `config.yaml`, move every form into a file of its own, replace `table`
   fields, and drop the removed environment variables.
3. If you mount the base configuration from a ConfigMap, rename its key to `config.yaml`
   and point `forms.configMap.key` at it (or take the new defaults). Move the forms into
   the ConfigMap behind `forms.extraFormsConfigMap`.
4. Leave `ANSIBLE_PATH` under `applications.server.env`: the app takes the playbooks from there and
   sends them to the runner. Move `PROCESS_MAX_BUFFER`, if you set it, to `applications.rte.env`.
5. Each job runs in a pod of its own (`containers.rte.podPerJob`, since 7.9.0), which has the
   playbook's folder and what its image holds, nothing else. For collections or Python libraries the
   RTE image lacks, build your own on `ansibleforms-rte-full` or `ansibleforms-rte-core` (see the
   [examples](https://github.com/ansibleforms/rte/tree/main/examples)) and set `containers.rte.image`.
   For files your playbooks read elsewhere, such as an `ansible.cfg`, roles, the SSH key or a custom
   CA, list each path in `containers.rte.podPerJob.mounts`. A path on the app's volume needs only
   that; one of `containers.server.extraVolumes` also needs its mount in `containers.rte.extraVolumeMounts`. See
   [A pod per job](README.md#a-pod-per-job).
6. Leave `NODE_EXTRA_CA_CERTS`, and the mount of its CA, on the server: the app itself needs them
   (LDAP, AWX, git repositories). The variable does not reach the jobs: a playbook that needs the CA
   takes it from its image or from a mount of step 5.
7. Launch validation is on: `LAUNCH_VALIDATION` defaults to `enforce` (6.5: `off`). A launch
   through the REST API must also send `rawFormData`, the raw field values, as the browser
   does. Set `LAUNCH_VALIDATION: log` under `applications.server.env` first to see in
   the log what would be refused; `off` restores 6.5's behaviour.
8. An admin who still signs in with the public default password, `AnsibleForms!123`, has to
   choose a new one first: until then every other API call answers 403
   `password_change_required`. Change it before the upgrade, and update the scripts that
   sign in with it.
9. With Argo CD, Flux or anything else that renders with `helm template`, set
   `applications.mysql.user: root` (or the user your release connects as) before the
   upgrade: the chart cannot read it back from the cluster there, and refuses to guess.
   Set `applications.server.env.ACCESS_TOKEN_SECRET` and `applications.rte.token` (or
   `containers.rte.existingTokenSecret`) too, which the chart cannot generate there.
   `helm upgrade` needs none of this.
10. Remove the images your values file names, or move them to this chart's: with
    `containers.server.image` still on `6.5.x`, the old app starts again after the upgrade.
11. The bundled MySQL goes from 8.4 to 9.7. Do the steps of
    [Upgrading the bundled MySQL](README.md#upgrading-the-bundled-mysql) while it still runs 8.4.
12. Upgrade the chart. On its first start 7 migrates the database, and the `rte` runner
    appears as the default under Connections > Runners.

With `containers.rte.podPerJob.enabled: false` the jobs run in the RTE container instead, on the
app's volume. Then set `ANSIBLE_PATH` under `applications.rte.env` as well, mount what the playbooks
read with `containers.rte.extraVolumeMounts` alone, and leave `podPerJob.mounts` out.

To stay on 6, pin the chart: `--version "~6"`.

## 6.5.5

AnsibleForms 6.5.5.

### Changed

- **The default image is AnsibleForms 6.5.5**,
  `ghcr.io/ansibleforms/ansibleforms:6.5.5`, and `appVersion` follows. See the
  [6.5.5 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/6.5.5).

## 6.5.4

AnsibleForms 6.5.4.

### Changed

- **The default image is AnsibleForms 6.5.4**,
  `ghcr.io/ansibleforms/ansibleforms:6.5.4`, and `appVersion` follows. See the
  [6.5.4 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/6.5.4).

## 6.5.3

AnsibleForms 6.5.3.

### Changed

- **The default image is AnsibleForms 6.5.3**,
  `ghcr.io/ansibleforms/ansibleforms:6.5.3`, and `appVersion` follows. See the
  [6.5.3 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/6.5.3).

## 6.5.2

AnsibleForms 6.5.2.

### Changed

- **The default image is AnsibleForms 6.5.2**,
  `ghcr.io/ansibleforms/ansibleforms:6.5.2`, and `appVersion` follows. See the
  [6.5.2 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/6.5.2).

## 6.5.1

AnsibleForms 6.5.1.

### Changed

- **The default image is AnsibleForms 6.5.1**,
  `ghcr.io/ansibleforms/ansibleforms:6.5.1`, and `appVersion` follows. See the
  [6.5.1 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/6.5.1).

## 6.5.0

AnsibleForms 6.5.0.

### Changed

- **The default image is AnsibleForms 6.5.0**,
  `ghcr.io/ansibleforms/ansibleforms:6.5.0`, and `appVersion` follows. See the
  [6.5.0 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/6.5.0).

## 6.4.1

AnsibleForms 6.4.1.

### Changed

- **The default image is AnsibleForms 6.4.1**,
  `ghcr.io/ansibleforms/ansibleforms:6.4.1`, and `appVersion` follows. See the
  [6.4.1 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/6.4.1).

## 6.4.0

AnsibleForms 6.4.0.

### Changed

- **The default image is AnsibleForms 6.4.0**,
  `ghcr.io/ansibleforms/ansibleforms:6.4.0`, and `appVersion` follows. See the
  [6.4.0 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/6.4.0).

## 6.3.1

AnsibleForms 6.3.1.

### Changed

- **The default image is AnsibleForms 6.3.1**,
  `ghcr.io/ansibleforms/ansibleforms:6.3.1`, and `appVersion` follows. See the
  [6.3.1 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/6.3.1).

## 6.3.0

AnsibleForms 6.3.0.

### Changed

- **The default image is AnsibleForms 6.3.0**,
  `ghcr.io/ansibleforms/ansibleforms:6.3.0`, and `appVersion` follows. See the
  [6.3.0 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/6.3.0).

## 6.2.1

AnsibleForms 6.2.1.

### Changed

- **The default image is AnsibleForms 6.2.1**,
  `ghcr.io/ansibleforms/ansibleforms:6.2.1`, and `appVersion` follows. See the
  [6.2.1 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/6.2.1).

## 6.2.0

AnsibleForms 6.2.0.

### Changed

- **The default image is AnsibleForms 6.2.0**,
  `ghcr.io/ansibleforms/ansibleforms:6.2.0`, and `appVersion` follows. See the
  [6.2.0 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/6.2.0).

## 6.1.5

AnsibleForms 6.1.5.

### Changed

- **The default image is AnsibleForms 6.1.5**,
  `ghcr.io/ansibleforms/ansibleforms:6.1.5`, and `appVersion` follows. See the
  [6.1.5 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/6.1.5).

## 6.1.4

AnsibleForms 6.1.4.

### Changed

- **The default image is AnsibleForms 6.1.4**,
  `ghcr.io/ansibleforms/ansibleforms:6.1.4`, and `appVersion` follows. See the
  [6.1.4 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/6.1.4).

## 6.1.2

AnsibleForms 6.1.2.

### Changed

- **The default image is AnsibleForms 6.1.2**,
  `ghcr.io/ansibleforms/ansibleforms:6.1.2`, and `appVersion` follows. See the
  [6.1.2 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/6.1.2).

## 6.1.0

AnsibleForms 6.1.0.

### Changed

- **The default image is AnsibleForms 6.1.0**,
  `ghcr.io/ansibleforms/ansibleforms:6.1.0`, and `appVersion` follows. See the
  [6.1.0 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/6.1.0).

## 6.0.2

AnsibleForms 6.0.2.

### Changed

- **The default image is AnsibleForms 6.0.2**,
  `ghcr.io/ansibleforms/ansibleforms:6.0.2`, and `appVersion` follows. See the
  [6.0.2 release notes](https://github.com/ansibleforms/ansibleforms/releases/tag/6.0.2).

## 6.0.0

AnsibleForms 6.0.0, and the first release of the chart. From here on the chart version is
the AnsibleForms version it installs.

### Added

- **The server and a bundled MySQL**, each with its own PersistentVolumeClaim, a Service, and
  an optional Ingress with HTTP or HTTPS. `files/schema.sql` creates the base schema on the
  first start.
- **Credentials from a Secret**: the chart's own `<release>-secrets`, one you manage
  (`secrets.existingSecret`), or values the chart generates and keeps across upgrades
  (`secrets.generate`). It refuses to render the placeholder passwords from `values.yaml`.
- **A database of your own** with `mysql.enabled: false` and `applications.mysql.host`.
- **The restricted Pod Security Standard**: both pods run as a pinned non-root user with
  `fsGroup` owning their volumes, and no root init container.
- **Health checks** on both components, with a startup probe that holds the liveness probe
  back while the database initialises.
- **`networkPolicy.enabled`**: only the server may open a connection to the bundled MySQL.
- **Rollout checksums**: changing the Secret or `mysql.config` restarts what reads it, and
  `rollOnChange.external` does the same for objects the chart does not own.
- **Scheduling and metadata** on both components: `nodeSelector`, `tolerations`, `affinity`,
  `topologySpreadConstraints`, `imagePullSecrets`, `commonLabels`, `commonAnnotations`,
  `podLabels`, `podAnnotations`, `extraEnv`, `extraEnvFrom`, `extraVolumes` and service
  annotations.
- **`values.schema.json`**, a `NOTES.txt` and a `helm test` that fetches the front page and
  checks the database answers.
- **Forms and `custom.js` from ConfigMaps** (`forms.configMap`, `forms.extraFormsConfigMap`, `forms.customJs`).

### Upgrading from the chart in the repository before its first release

The chart was installed from a clone before it was released. Coming from there:

- **Four resources are renamed**: `server`, `mysql`, `mysql-my-cnf` and `mysql-init-script`
  become `<release>-server`, `<release>-mysql`, `<release>-mysql-my-cnf` and
  `<release>-mysql-init`. Helm creates the new ones and removes the old, which rolls both
  pods once. The Secret, the Ingress and both PersistentVolumeClaims keep their names, so
  no storage is touched.
- **`applications.mysql.host` defaults to `<release>-mysql`** instead of the literal `mysql`.
- **Selectors change**: anything selecting on `app.kubernetes.io/name: server` or
  `name: mysql` needs `app.kubernetes.io/component: server` or `component: database`.
- **`mysql_deployment.enabled` is now `mysql.enabled`.**
- **The `prepare-persistent-volume` init container is gone**; delete it from a copy of
  `values.yaml` you keep. If your storage ignores `fsGroup` (NFS with `root_squash`), set
  `containers.<component>.podSecurityContext` and `securityContext` to `null` and put it back.
- **The server's update strategy is `Recreate`**, since the volume is ReadWriteOnce.
