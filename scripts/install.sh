#!/bin/bash
set -eu
kubectl get ns joblab >/dev/null 2>&1 || kubectl create namespace joblab
kubectl -n joblab get secret dashboard >/dev/null 2>&1 || openssl rand -hex 20 | tr -d '\n' | kubectl -n joblab create secret generic dashboard --from-file=password=/dev/stdin
helm upgrade --install shortlist chart -n joblab --wait --timeout 3m "$@"
