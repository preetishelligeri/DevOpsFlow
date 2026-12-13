# DevOpsFlow - Enterprise CI/CD Pipeline

**Developer -> GitHub -> CI -> Security -> Docker -> GHCR -> CD -> AWS EC2 -> Health Check -> Rollback**

A small Flask service is the deployment target; the project is the automation around it: testing, security scanning, image build and publishing, gated deployment to EC2, health verification, and automatic and manual rollback.

## What is in the repo
| Area | Where | Tools |
|---|---|---|
| App + tests | `app/`, `tests/test_main.py` | Flask, gunicorn, pytest |
| CI | `.github/workflows/ci.yml` | ruff (lint + format), pytest + JUnit report, shellcheck, Docker build + smoke run |
| Security | `.github/workflows/security.yml` | bandit, pip-audit, gitleaks, Trivy (filesystem), weekly schedule, Dependabot |
| Build & publish | `.github/workflows/build-push.yml` | Buildx, GHCR, tags `sha-xxxxxxx` / `1.2.3` / `1.2` / `latest`, Trivy image scan, run-the-published-image check, GitHub Release on `v*.*.*` tags |
| CD | `.github/workflows/deploy.yml` + `.github/actions/ssh-deploy` | auto to **dev**, approval-gated **prod** (GitHub Environments), manual deploy input |
| Rollback | `.github/workflows/rollback.yml`, `deployment/rollback.sh` | previous-version restore + health check |
| Server scripts | `deployment/deploy.sh`, `rollback.sh`, `healthcheck.sh`, `setup-ec2.sh` | Bash, Docker |
| Docs | `docs/architecture.md`, `docs/SETUP.md`, `docs/EVIDENCE.md` | Mermaid diagram, step-by-step guide |

Security choices: workflows default to `contents: read`; deployment credentials live in GitHub Environment secrets; the registry token goes over SSH stdin (never on a command line); SSH uses a pinned host key (`StrictHostKeyChecking=yes`); the container runs as non-root; images are built only after CI and security pass.

## Try it locally
```bash
pip install -r requirements-dev.txt
ruff check . && pytest -q            # 5 app tests
bash tests/deployment/test_scripts.sh  # deploy/rollback logic against a fake docker
docker build -t devopsflow . && docker run -p 8000:8000 devopsflow
curl localhost:8000/health
```

## Set up the real pipeline
Follow **docs/SETUP.md** (GitHub repo + branch protection, EC2 + security group, Environments and secrets). Then record the proof listed in **docs/EVIDENCE.md**.

## Branching and releases
`feature/*` -> PR -> `develop` (auto-deploys to dev) -> PR -> `main` (deploys to prod after approval). Release with `git tag vX.Y.Z && git push --tags`.

## Demonstrating failure and rollback
Run **Deploy** manually with `simulate_failure = true`: the new container starts unhealthy, the health check fails, `deploy.sh` restores the previous container and exits non-zero, and the log ends with `ROLLED_BACK`. The **Rollback** workflow restores the previous version on demand.

## Verification status (be honest in interviews)
| Part | Status |
|---|---|
| App, unit tests, ruff, bandit | Run and passing locally |
| `healthcheck.sh` | Run against a real gunicorn process (healthy, unhealthy and wrong-build cases) |
| `deploy.sh` / `rollback.sh` | Tested with a stubbed docker/curl: good deploy, bad deploy with auto-rollback, forced-unhealthy deploy, manual rollback, input validation; shellcheck-clean |
| Dockerfile, GitHub Actions workflows, EC2 deployment | **Written, not yet run.** YAML parses, but the first real run may need small fixes. This project counts as complete only after you capture the evidence in `docs/EVIDENCE.md`. |

## Not included (by design)
Kubernetes, Terraform, databases, data pipelines, ML. Natural next steps: Terraform for the EC2 instance, blue/green deploys, a domain with HTTPS (Caddy/nginx), Slack notifications.

## License
MIT
