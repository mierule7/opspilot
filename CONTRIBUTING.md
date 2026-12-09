# Contributing to OpsPilot

Welcome! This guide gets you from `git clone` to a running environment in ~15 minutes.

## Prerequisites

Install these before starting:

- [Docker Desktop](https://www.docker.com/products/docker-desktop/) (with Kubernetes enabled)
- [Helm 3+](https://helm.sh/docs/intro/install/)
- [kubectl](https://kubernetes.io/docs/tasks/tools/)
- [Java 17](https://adoptium.net/)
- [Node/VS Code optional but recommended]

Run these commands. If any fails, install it before continuing.

Verify:

```bash
docker version  # Docker Desktop with K8s enabled
kubectl version --client
helm version    # winget install Helm.Helm
java -version   # winget install EclipseAdoptium.Temurin.17.JDK
```

## The "One-Time" Manual Step: Cloud Services

Since we use shared cloud services (Neon for the database, Infisical for secrets), your local K8s cluster connects to the **same data** as the live demo. You don't need to set up databases locally.

The only manual step is generating **your own Infisical machine identity** (because credentials are per-developer, not shared):

1. Go to [app.infisical.com](https://app.infisical.com) and ask the project owner for `Viewer` access to `opspilot-app`.
2. Go to **Access Control → Machine Identities → Create Identity**.
3. Name: `k8s-operator-<your-name>`, Method: Universal Auth.
4. Attach to `opspilot-app` with `Viewer` role.
5. Copy Client ID + Client Secret.
6. Paste them into the bootstrap script prompt.

> **Note:** If you want to test locally without touching cloud data, you can uncomment the local Postgres block in `bootstrap.ps1` and set `SPRING_DATASOURCE_URL` to the localhost URL.