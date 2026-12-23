# P02: 2-Tier Flask + MySQL 8.0 (Docker, Kustomize, Jenkins, GitHub Actions & ArgoCD GitOps)

A production-style **2-tier containerized web application** built with **Python Flask (Gunicorn)** and **MySQL 8.0**, designed for progressive learning from local Docker Compose to multi-environment **Kubernetes (Kustomize + ArgoCD)** and **AWS EKS (External Secrets Operator)**.

---

## Architecture Overview

- **Tier 1 — Web/App (`p02-flask-app`)**: Multi-stage non-root Docker image (`stguser`) running Gunicorn on port `5000`, serving a message board UI (`/`), form submission (`POST /submit`), and database-aware health probe (`GET /health`).
- **Tier 2 — Database (`p02-mysql`)**: MySQL 8.0 backed by persistent storage (`p02_mysql_data` volume in Docker Compose, `PersistentVolumeClaim` in Kubernetes). Port `3306` is isolated inside the private network (`p02-net` / `ClusterIP`).
- **GitOps Promotion**: Kustomize `base/` + 6 overlays (`dev`, `qa`, `perf`, `uat`, `pre-prod`, `prod`) managed by an ArgoCD `ApplicationSet`.

---

## Zero-Hardcoded-Secrets Strategy

| Environment | Where Credentials Live | How the App Receives Them |
|---|---|---|
| **Local Docker Compose** | `.env` (gitignored; copy from `.env.example`) | Compose env substitution |
| **Local KinD / OrbStack K8s** | `k8s/base/secret.yaml` (Base64 encoded) | `secretKeyRef` into Pods |
| **Jenkins Direct CI/CD** | Jenkins Credentials (`p02-mysql-*`, `dockerhub-creds`) | Temporary masked `.env`, deleted in `post { always }` |
| **GitHub Actions** | Repo Secrets & Variables | `secrets.*` / `vars.*` |
| **AWS EKS Production** | AWS Secrets Manager (`p02/<env>/mysql`) | External Secrets Operator (`ClusterSecretStore` + `ExternalSecret`) |

---

## Quick Start (Local Docker Compose)

```bash
cp .env.example .env
docker compose up -d --build
curl -i http://localhost:5005/health
