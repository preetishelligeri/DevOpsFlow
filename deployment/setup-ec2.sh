#!/usr/bin/env bash
# One-time setup of a fresh Ubuntu 22.04/24.04 EC2 instance. Run as the default 'ubuntu' user.
set -euo pipefail
sudo apt-get update -y
sudo apt-get install -y ca-certificates curl docker.io
sudo systemctl enable --now docker
sudo usermod -aG docker "$USER"          # log out/in once for the group to apply
mkdir -p "$HOME/devopsflow/deployment" "$HOME/devopsflow/dev" "$HOME/devopsflow/prod"
echo "Done. Re-login, then verify:  docker ps"
echo "Open ONLY these inbound ports in the security group: 22 (your IP only), 8080 (prod), 8081 (dev)."
