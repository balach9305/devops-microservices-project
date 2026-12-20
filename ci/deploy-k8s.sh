#!/usr/bin/env bash

set -euo pipefail

k() {
    minikube kubectl -- "$@"
}

echo "Verifying Kubernetes cluster"

k get nodes

echo "Creating application namespace"

k create namespace voting \
    --dry-run=client -o yaml | k apply -f -

echo "Configuring lab database credentials"

k -n voting create secret generic voting-db-auth \
    --from-literal=username=postgres \
    --from-literal=password=postgres \
    --dry-run=client -o yaml | k apply -f -

echo "Creating persistent storage"

k apply -f k8s/storage.yaml

echo "Rendering application image references"

envsubst '${IMAGE_NAMESPACE} ${IMAGE_TAG}' \
    < k8s/application.yaml \
    > kubernetes-deployed.yaml

echo "Deploying application"

k -n voting apply -f kubernetes-deployed.yaml

echo "Configuring autoscaling"

k -n voting apply -f k8s/hpa.yaml

echo "Verifying application deployments"

for service in redis db vote worker result
do
    k -n voting rollout status \
        deployment/"$service" --timeout=300s
done

k -n voting get deployments
k -n voting get pods
k -n voting get services
k -n voting get pvc
k -n voting get hpa

echo "Kubernetes deployment completed successfully"
