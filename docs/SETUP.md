# Setup guide (do these in order)

## 0. Local tools
Python 3.12, Git, Docker Desktop, VS Code. `pip install -r requirements-dev.txt`
Check locally: `ruff check . && pytest -q && bash tests/deployment/test_scripts.sh`
Run the container: `docker build -t devopsflow . && docker run -p 8000:8000 devopsflow` -> http://localhost:8000/health

## 1. GitHub repository
1. Create a repo `DevOpsFlow` (public makes GHCR free and simple), push this code to `main`; create a `develop` branch.
2. Settings -> Branches -> protect `main`: require pull request + require status checks (CI, Security).
3. Settings -> Actions -> General -> Workflow permissions: **Read repository contents** (our workflows request more only where needed).

## 2. AWS EC2
1. Launch **Ubuntu 22.04/24.04, t3.micro or t2.micro (free-tier eligible)**; create a key pair (`.pem`).
2. Security group inbound: **22 from My IP only**, **8080** and **8081** from anywhere (or your IP). Nothing else.
3. SSH in and run `deployment/setup-ec2.sh` (installs Docker, creates folders). Log out and back in.
4. Collect the host key for the pipeline (run on your laptop):  `ssh-keyscan -t ed25519 <EC2_PUBLIC_IP>`
5. Use an Elastic IP so the address survives restarts. Stop or terminate the instance when you are not using it.
6. Create a dedicated, limited deploy user rather than reusing your personal key if you can.

## 3. GitHub Environments and secrets
Settings -> Environments: create **development** and **production**. On production add **Required reviewers** (yourself). 
Add these secrets in each environment (or at repo level if both use the same host):

| Secret | Value |
|---|---|
| `EC2_HOST` | EC2 public IP / DNS |
| `EC2_USER` | `ubuntu` |
| `EC2_SSH_KEY` | full contents of the private `.pem` |
| `EC2_KNOWN_HOSTS` | output of `ssh-keyscan` from step 2.4 |
| `GHCR_READ_TOKEN` | a Personal Access Token with only `read:packages` (EC2 uses it to pull the image) |

If you make the GHCR package public you can drop the token, but keep the login step for private repos.

## 4. First run
1. Push to `develop` -> CI + Security + Build and Push run -> Deploy auto-deploys to **dev** (http://EC2_IP:8081/health).
2. Merge to `main` -> after Build and Push, **prod** waits for your approval -> http://EC2_IP:8080/health.
3. Release: `git tag v1.0.0 && git push origin v1.0.0` -> image tagged `1.0.0`, `1.0`, `sha-...`, plus a GitHub Release.

## 5. Capture the evidence (this is what makes the project "complete")
See `docs/EVIDENCE.md` for the exact steps: successful deploy, **failed deploy + automatic rollback**, manual rollback.
