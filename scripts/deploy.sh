#!/bin/bash
set -euo pipefail
IMAGE=$1; NS=besoins; REGION=${AWS_REGION:-eu-west-3}
apply() { "$@" --dry-run=client -o yaml | kubectl apply -f -; }
kubectl apply -f k8s/namespace.yaml
set +x
apply kubectl -n $NS create secret generic app-secrets --from-literal=DB_PASS="$DB_PASS" \
  --from-literal=DB_ROOT_PASS="$DB_ROOT_PASS" --from-literal=WEBHOOK_SECRET="$WEBHOOK_SECRET"
apply kubectl -n $NS create secret docker-registry ecr --docker-server="${IMAGE%%/*}" \
  --docker-username=AWS --docker-password="$(aws ecr get-login-password --region $REGION)"
apply kubectl -n $NS create configmap db-init --from-file=init.sql=sql/expression_besoin.sql
kubectl apply -f k8s/mariadb.yaml
kubectl -n $NS rollout status statefulset/mariadb --timeout=300s
sed "s#IMAGE_PLACEHOLDER#$IMAGE#" k8s/app.yaml | kubectl apply -f -
if ! kubectl -n $NS rollout status deploy/besoins --timeout=180s; then
  kubectl -n $NS rollout undo deploy/besoins; exit 1
fi
