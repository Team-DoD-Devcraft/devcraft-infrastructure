# Infrastructure Security Policy

- **Never commit `.env` files, MongoDB Atlas passwords, private keys, or API secrets** into this repository. Keep `.env.example` strictly limited to safe placeholders.
- **Database Permissions:** Each microservice container must receive only its own scoped least-privilege `MONGO_URI` via runtime environment injection — never bake credentials into images or `compose.yaml`.
- **Network Safety:** Expose only required service ports locally and rely on `/api/ready` health checks (`condition: service_healthy`) for container dependencies.
- **Reporting:** Report infrastructure vulnerabilities privately via **GitHub Private Vulnerability Reporting** (`Security -> Advisories`) or directly to organization Owners.
