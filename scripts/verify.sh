#!/bin/bash
set -euo pipefail
python3 scripts/check-prose.py
python3 -m unittest discover -s app -v
for script in scripts/*.sh infra/network/bootstrap.sh; do bash -n "$script"; done
helm lint chart
helm template shortlist chart --set autoscale=true >/dev/null
terraform fmt -recursive -check infra
for root in platform cluster network; do
  terraform -chdir="infra/$root" init -backend=false -input=false -lockfile=readonly >/dev/null
  terraform -chdir="infra/$root" validate -no-color
done
