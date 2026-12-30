#!/bin/bash
# Usage : GRAFANA_PASSWORD=... ./monitoring/install.sh
set -euo pipefail
: "${GRAFANA_PASSWORD:?définir GRAFANA_PASSWORD}"
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
helm upgrade --install mon prometheus-community/kube-prometheus-stack -n monitoring --create-namespace \
  -f monitoring/values.yaml --set grafana.adminPassword="$GRAFANA_PASSWORD" --wait
kubectl apply -f monitoring/besoins-monitoring.yaml
echo "Grafana : kubectl -n monitoring port-forward svc/mon-grafana 3000:80"
