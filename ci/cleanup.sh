#!/usr/bin/env bash

set -euo pipefail

: "${IMAGE_NAMESPACE:?IMAGE_NAMESPACE must be set}"

k() {
    minikube kubectl -- --context=minikube "$@"
}

echo "===== Starting Cleanup ====="

echo "Removing Vote PodMonitor"

k delete podmonitor vote-monitor \
    -n monitoring --ignore-not-found

echo "Removing Prometheus instance first"

k delete prometheus lab-monitoring-prometheus \
    -n monitoring \
    --ignore-not-found \
    --wait=true \
    --timeout=10m

echo "Removing Prometheus and Grafana"

helm uninstall monitoring \
    --namespace monitoring \
    --kube-context minikube \
    --ignore-not-found \
    --wait --timeout 10m

echo "Removing Kubernetes application resources"

k delete namespace voting monitoring \
    --ignore-not-found \
    --wait=true --timeout=5m

echo "Removing persistent volume"

k delete pv voting-postgres-pv \
    --ignore-not-found

echo "Removing application Docker containers"

for id in $(docker ps -aq \
    --filter label=com.docker.compose.project); do

    project=$(docker inspect \
        --format '{{index .Config.Labels "com.docker.compose.project"}}' \
        "$id")

    case "$project" in
        voting-ft-*)
            docker stop "$id"
            docker rm "$id"
            ;;
    esac
done

echo "Removing locally generated application images"

for service in vote result worker; do

    repo="${IMAGE_NAMESPACE}/voting-${service}"

    images=$(docker image ls \
        --filter "reference=${repo}:build-*" \
        --format '{{.Repository}}:{{.Tag}}')

    for image in $images; do
        docker image rm "$image"
    done
done

echo "===== Verification ====="

k get namespaces
k get pv

docker image ls \
    --filter "reference=${IMAGE_NAMESPACE}/voting-*:build-*"

echo "===== Cleanup Completed Successfully ====="
