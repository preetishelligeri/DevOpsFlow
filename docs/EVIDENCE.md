# Evidence checklist (fill in after running on real GitHub + EC2)

A CI/CD project is complete when the workflows have actually run. Collect these and link/screenshot them in the README.

| # | Demonstration | How | Evidence |
|---|---|---|---|
| 1 | CI fails on bad code | Push a commit with a failing test or lint error on a branch | link to red run + screenshot |
| 2 | CI passes + image published | Merge to `develop` | link to green run, GHCR package page |
| 3 | Security scans run | Security workflow | uploaded `python-security-reports` artifact |
| 4 | Dev deploy | Automatic after Build and Push | `curl http://EC2_IP:8081/version` output |
| 5 | Prod deploy with approval | Merge to `main`, approve | screenshot of approval gate + `curl :8080/version` |
| 6 | **Failed deploy -> automatic rollback** | Actions -> Deploy -> Run workflow: env `prod`, tag of any built image, **simulate_failure = true** | red run log showing `FAILED health check ... ROLLED_BACK`; `curl :8080/version` still shows the old build |
| 7 | **Manual rollback** | Actions -> Rollback -> env `prod` | log showing `ROLLBACK_SUCCESS`; `curl :8080/version` shows previous build |
| 8 | Deployment history | on EC2: `cat ~/devopsflow/prod/deployments.log` | paste into README |
| 9 | Release | push tag `v1.0.0` | GitHub Release page |

Tip for step 7: deploy two different good builds first, so a previous version exists.
