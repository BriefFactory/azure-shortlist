#!/bin/bash
set -euo pipefail
for image in "$@"; do
 docker save "$image" | docker exec -i joblab-control-plane ctr -n k8s.io images import -
done
