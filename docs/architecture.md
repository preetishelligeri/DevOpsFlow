# Architecture

```mermaid
flowchart LR
  Dev[Developer] -->|push / PR| GH[GitHub]
  GH --> CI[CI: ruff, pytest, docker build + smoke]
  GH --> SEC[Security: bandit, pip-audit, gitleaks, trivy fs]
  CI --> BP{Build and Push}
  SEC --> BP
  BP -->|sha-xxxxxxx, semver, latest| GHCR[(GHCR)]
  BP -->|trivy image scan + run check| GHCR
  GHCR --> DD[Deploy: dev, automatic]
  DD --> DP[Deploy: prod, manual approval]
  DD -->|ssh| EC2dev[EC2 :8081 dev container]
  DP -->|ssh| EC2prod[EC2 :8080 prod container]
  EC2prod --> HC{healthcheck.sh}
  HC -->|fail| RB[automatic rollback to previous container]
  HC -->|ok| OK[record current/previous image + history log]
  RBW[Rollback workflow] -->|manual| EC2prod
```

## Deployment state on the server (`~/devopsflow/<env>/`)
| File | Meaning |
|---|---|
| `current_image` | image that last passed its health check |
| `previous_image` | the version before it (target for rollback) |
| `deployments.log` | timestamped history: START / SUCCESS / FAILED / ROLLED_BACK / ROLLBACK_SUCCESS |

## Deploy algorithm (`deployment/deploy.sh`)
1. login to GHCR (token on stdin) and pull the new image
2. stop + rename the running container to `<name>-previous` (kept, not deleted)
3. start the new container, then health-check it, requiring the new build's git SHA
4. success -> record current/previous and delete the old container (old image stays on disk)
5. failure -> remove the new container, rename `-previous` back, start it, health-check it, log `ROLLED_BACK`, exit 1 so the workflow shows red
