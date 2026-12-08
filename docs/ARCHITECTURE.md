# OpsPilot Architecture & Threat Model

## System Architecture

```text
[ Developer ]
      │
      ▼
[ Spring Boot UI ] ──(JWT)──> [ REST API ]
                                   │
                     ┌─────────────┴─────────────┐
                     ▼                           ▼
             [ PostgreSQL ]               [ RabbitMQ ]
             (Helm/StatefulSet)           (Task Queue)
                     ▲                           │
                     │                           ▼
                     └─────────────────── [ Worker Service ]
                                                 │
                                                 ▼
                                           [ Kafka Topic ]
                                           (Event Stream)
```
