#!/bin/bash
set -euo pipefail
group=${TF_VAR_prefix}-delivery
acr=${TF_VAR_prefix}acr
image=$acr.azurecr.io/shortlist:$TAG
app(){ az containerapp "$@" -g "$group" -n shortlist; }
old=$(az containerapp revision list -g "$group" -n shortlist --query '[?properties.trafficWeight==`100`].name | [0]' -o tsv)
test -n "$old"
cfg=$(mktemp -d)
trap 'rm -f "$cfg/config.json"; rmdir "$cfg" || true' EXIT
az acr login -n "$acr" --expose-token --query accessToken -o tsv | docker --config "$cfg" login "$acr.azurecr.io" -u 00000000-0000-0000-0000-000000000000 --password-stdin
docker tag "shortlist:$TAG" "$image"
docker --config "$cfg" push "$image"
app ingress traffic set --revision-weight "$old=100" -o none
app update --image "$image" --set-env-vars RELEASE="$TAG" FAULT=none -o none
candidate=$(app show --query properties.latestRevisionName -o tsv)
test "$candidate" != "$old"
fqdn=$(az containerapp revision show -g "$group" -n shortlist --revision "$candidate" --query properties.fqdn -o tsv)
curl -fsS --max-time 60 --retry 5 --retry-all-errors "https://$fqdn/" | grep 'Job applications' >/dev/null
app ingress traffic set --revision-weight "$candidate=100" -o none
