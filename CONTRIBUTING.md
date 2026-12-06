# Contributing to OpsPilot

Welcome! This guide gets you from `git clone` to a running environment in ~15 minutes.

## Prerequisites

Install these before starting:
- [Docker Desktop](https://www.docker.com/products/docker-desktop/) (with Kubernetes enabled)
- [Helm 3+](https://helm.sh/docs/intro/install/)
- [kubectl](https://kubernetes.io/docs/tasks/tools/)
- [Java 17](https://adoptium.net/)
- [Node/VS Code optional but recommended]

Verify:
```bash
docker version
kubectl version --client
helm version
java -version