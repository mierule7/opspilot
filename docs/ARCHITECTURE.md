# OpsPilot Architecture & Threat Model

## System Architecture

## Multi-Environment Architecture

```text
                    ┌────────────────────┐
                    │  GitHub Repository │
                    └──────────┬─────────┘
                               │ Git Push
                               ▼
                    ┌────────────────────┐
                    │  GitHub Actions CI │
                    └──────────┬─────────┘
                               │ Docker Image
                               ▼
              ┌────────────────┴────────────────┐
              ▼                                 ▼
    ┌─────────────────────┐         ┌─────────────────────┐
    │  Local K8s (Docker) │         │   Render (Cloud)    │
    │  + Argo CD (GitOps) │         │   + Auto-Deploy     │
    │  + RabbitMQ + Kafka │         │   (Demo Mode)       │
    └──────────┬──────────┘         └──────────┬──────────┘
               │                               │
               │     Shared Cloud Resources    │
               ├───────────────┬───────────────┤
               ▼               ▼               ▼
        ┌────────────┐  ┌────────────┐  ┌────────────┐
        │ Neon DB    │  │ Infisical  │  │  JWT Secret│
        │ (Postgres) │  │  (Secrets) │  │  (Shared)  │
        └────────────┘  └────────────┘  └────────────┘
```
