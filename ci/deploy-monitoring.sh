#!/usr/bin/env bash

set -euo pipefail

k() {
    minikube kubectl -- "$@"
}

echo "Configuring Prometheus Helm repository"

helm repo add prometheus-community \
    https://prometheus-community.github.io/helm-charts \
    --force-update

helm repo update

echo "Installing Prometheus and Grafana"

helm upgrade --install monitoring \
    prometheus-community/kube-prometheus-stack \
    --namespace monitoring \
    --create-namespace \
    --values monitoring/values.yaml \
    --wait \
    --timeout 12m

echo "Configuring application monitoring"

k apply -f monitoring/vote-podmonitor.yaml

echo "Verifying monitoring components"

k -n monitoring get pods

k -n monitoring get services

k -n monitoring get podmonitors

helm list -n monitoring

echo "Monitoring deployment completed successfully"
