# The versions CI tests against, one FROM line each, kept here so Dependabot can bump them:
# its docker ecosystem reads Dockerfiles, not workflow variables. Never built; the
# workflows read the image references from this file.
#
#   kind-node    The Kubernetes every kind cluster runs. Its tag is the Kubernetes version,
#                which the kubeconform schema check uses too. A node image needs the kind
#                release that built it. kind (and kubectl) come from helm/kind-action,
#                pinned to an exact release in ci.yml that Dependabot bumps; its defaults
#                follow kind.
#   kubeconform  The schema validator.
#   calico       The Calico release whose manifest the NetworkPolicy job installs.
#   helm         The helm the jobs run, and the release packages the chart with.
#   helm-docs    Writes VALUES.md, on a pull request and when the chart follows a release.
#   chart-testing The ct image (ct, helm, kubectl) that installs the chart in the install job.

# Traefik is a chart, not an image: traefik/Chart.yaml, beside this file.

FROM kindest/node:v1.37.0@sha256:a1ed56cfb0e7b93589bdf97c8cd566405a265939e3620fc4f5de89adff580ae5 AS kind-node
FROM ghcr.io/yannh/kubeconform:v0.8.0 AS kubeconform
FROM calico/node:v3.33.1 AS calico
FROM quay.io/helmpack/chart-testing:v3.15.0 AS chart-testing
FROM alpine/helm:3.16.2 AS helm
FROM jnorwood/helm-docs:v1.14.2 AS helm-docs
