#!/bin/bash
set -euo pipefail
[[ "$(kubectl config current-context)" == shortlist ]]
k(){ kubectl -n joblab "$@"; }
k get pods,hpa
k exec -i deploy/shortlist -- python - 500 < scripts/traffic.py
k delete pod "$(k get pods -l app=shortlist -o jsonpath='{.items[1].metadata.name}')" --wait=false
sleep 8
k rollout status deployment/shortlist --timeout=120s
k get pods,hpa
k exec deploy/shortlist -- python -c 'from urllib.request import urlopen
for u in ("http://grafana:3000/api/health","http://prometheus:9090/api/v1/query?query=sum(up)","http://shortlist/health"): print(u,urlopen(u).read())'
