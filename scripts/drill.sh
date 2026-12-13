#!/bin/bash
set -euo pipefail
[[ "$(kubectl config current-context)" == kind-joblab ]]
k(){ kubectl -n joblab "$@"; }
k get pods
k exec -i deploy/shortlist -- python - 300 < scripts/traffic.py
k delete pod "$(k get pods -l app=shortlist -o jsonpath='{.items[2].metadata.name}')" --wait=false
sleep 5
k rollout status deployment/shortlist --timeout=90s
k get pods
trap 'k scale deploy/shortlist --replicas=3' EXIT
k scale deploy/shortlist --replicas=2
fired=false
for i in {1..20}; do
 if curl -fsS localhost:19090/api/v1/alerts | python3 -c '
import json,sys
alerts=json.load(sys.stdin)["data"]["alerts"]
sys.exit(not any(a["labels"]["alertname"]=="ShortlistDegraded" and a["state"]=="firing" for a in alerts))'; then
   curl -fsS localhost:19090/api/v1/alerts
   echo
   fired=true
   break
 fi
 sleep 3
done
$fired || { echo "Expected ShortlistDegraded within 60 seconds" >&2; exit 1; }
k scale deploy/shortlist --replicas=3
trap - EXIT
k rollout status deployment/shortlist --timeout=90s
if helm upgrade shortlist chart -n joblab --set fault=readiness --atomic --timeout 35s; then exit 1; fi
helm history shortlist -n joblab
helm history shortlist -n joblab -o json | python3 -c '
import json,sys
history=json.load(sys.stdin)
assert history[-2]["status"]=="failed"
assert history[-1]["status"]=="deployed" and "Rollback" in history[-1]["description"]' 
k get pods
k exec deploy/shortlist -- python -c 'import urllib.request;print(urllib.request.urlopen("http://shortlist/").status)'
