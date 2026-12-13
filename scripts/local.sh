#!/bin/bash
set -euo pipefail
if [[ -S "$HOME/.colima/default/docker.sock" ]]; then
 export DOCKER_HOST="unix://$HOME/.colima/default/docker.sock"
fi
docker build -t joblab:1 app
docker run --rm -p 127.0.0.1:4817:8080 joblab:1
