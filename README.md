# AnsibleForms Helm charts

[![CI](https://img.shields.io/github/actions/workflow/status/ansibleforms/helm-charts/ci.yml?branch=main&label=CI)](https://github.com/ansibleforms/helm-charts/actions/workflows/ci.yml)
[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/ansibleforms)](https://artifacthub.io/packages/search?repo=ansibleforms)
[![License](https://img.shields.io/badge/license-GPL--3.0-blue)](LICENSE)
[![Docs](https://img.shields.io/badge/docs-ansibleforms.com-informational)](https://ansibleforms.com)

The Helm chart that runs [AnsibleForms](https://github.com/ansibleforms/ansibleforms) and its MySQL database on Kubernetes,
installed and upgraded on a real cluster on every change. Documentation: [ansibleforms.com](https://ansibleforms.com/installation).

## Charts

| Chart | Description |
|---|---|
| [ansibleforms](charts/ansibleforms) | AnsibleForms and its MySQL database |

## Installing

The chart is published to a Helm repository and to the GitHub Container Registry as an OCI artifact.
Add the repository and write the default values to a file you can edit:

```bash
helm repo add ansibleforms https://ansibleforms.com/helm-charts/
helm repo update
helm show values ansibleforms/ansibleforms > my_values.yaml
```

Or install from the OCI registry: `oci://ghcr.io/ansibleforms/charts/ansibleforms`. The [chart's README](charts/ansibleforms/README.md)
covers storage, ingress, credentials and upgrades, and [VALUES.md](charts/ansibleforms/VALUES.md) lists every value with its default.

## The AnsibleForms ecosystem

The repositories that make up AnsibleForms:

| Repository | Description |
| ---------- | ----------- |
| [controller](https://github.com/ansibleforms/ansibleforms) | The Controller: self-service forms, Designer, REST API and jobs |
| [installer](https://github.com/ansibleforms/installer) | Installs or upgrades a Controller, Runner or Builder in one command |
| [docker](https://github.com/ansibleforms/docker) | Docker Compose setup for the Controller, with MySQL and samples |
| [helm-charts](https://github.com/ansibleforms/helm-charts) | Helm chart for the Controller and its database on Kubernetes |
| [runner](https://github.com/ansibleforms/runner) | The Runner: runs the Controller's playbooks and workflows in containers |
| [builder](https://github.com/ansibleforms/builder) | The Builder: builds the Ansible execution environments |
| [rte](https://github.com/ansibleforms/rte) | Ready-made Ansible execution environments (RTE): base, core and full |
| [website](https://github.com/ansibleforms/website) | Source of the documentation at ansibleforms.com |

## Contributing

Contributions are welcome. Start with these files:

- [CONTRIBUTING.md](CONTRIBUTING.md): the local checks, what CI runs and how a release is cut
- [CHANGELOG.md](charts/ansibleforms/CHANGELOG.md): the changes in every chart release
- [SECURITY.md](SECURITY.md): how to report a security issue

## License

[GPL-3.0](LICENSE).
