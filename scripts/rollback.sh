#!/bin/bash
set -euo pipefail
group=${TF_VAR_prefix}-delivery
app(){ az containerapp "$@" -g "$group" -n shortlist; }
old=$(az containerapp revision list -g "$group" -n shortlist --query '[?properties.trafficWeight==`100`].name | [0]' -o tsv)
test -n "$old"
host=$(app show --query properties.configuration.ingress.fqdn -o tsv)
check(){ curl -sS --max-time 60 -w ' HTTP %{http_code}\n' "$1"; }
check "https://$host/version"
app ingress traffic set --revision-weight "$old=100" -o none
app update --set-env-vars FAULT=homepage RELEASE=drill -o none
bad=$(app show --query properties.latestRevisionName -o tsv)
test "$old" != "$bad"
restore(){ app ingress traffic set --revision-weight "$old=100" -o none; }
trap restore EXIT
app ingress traffic set --revision-weight "$old=90" "$bad=10" -o none
app show --query properties.configuration.ingress.traffic
fqdn=$(az containerapp revision show -g "$group" -n shortlist --revision "$bad" --query properties.fqdn -o tsv)
response=$(check "https://$fqdn/")
echo "$response"
echo "$response" | grep -q 'Simulated release failure HTTP 503'
restore
trap - EXIT
az containerapp revision deactivate -g "$group" -n shortlist --revision "$bad" -o none
app show --query properties.configuration.ingress.traffic
sleep 6
curl -fsS "https://$host/" | grep 'Job applications' >/dev/null
check "https://$host/version"
