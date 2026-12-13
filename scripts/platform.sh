#!/bin/bash
set -euo pipefail
tf(){ terraform -chdir=infra/platform apply -no-color -auto-approve "$@"; }
tf -target=azurerm_container_registry.images -target=azurerm_role_assignment.pull -target=azurerm_container_app_environment.lab -target=azurerm_role_assignment.read
acr=${TF_VAR_prefix}acr
image=$acr.azurecr.io/shortlist:v1
docker build --platform linux/amd64 -t "$image" app
cfg=$(mktemp -d)
trap 'rm -f "$cfg/config.json"; rmdir "$cfg" || true' EXIT
az acr login -n "$acr" --expose-token --query accessToken -o tsv | docker --config "$cfg" login "$acr.azurecr.io" -u 00000000-0000-0000-0000-000000000000 --password-stdin
docker --config "$cfg" push "$image"
tf
