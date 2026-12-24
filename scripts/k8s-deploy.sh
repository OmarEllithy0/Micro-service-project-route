#!/usr/bin/env bash
# Builds all 5 microservice images, loads them into the local kind cluster, and deploys k8s/
set -euo pipefail
cd "$(dirname "$0")/.."

CLUSTER_NAME="${KIND_CLUSTER:-microshop}"

if ! kind get clusters 2>/dev/null | grep -qx "$CLUSTER_NAME"; then
  echo "Creating kind cluster '$CLUSTER_NAME'..."
  kind create cluster --config k8s/kind-config.yaml
fi

echo "Building microservice Docker images..."
docker build --provenance=false -t microshop/gateway:latest -f services/gateway/Dockerfile .
docker build --provenance=false -t microshop/user-service:latest services/user-service
docker build --provenance=false -t microshop/product-service:latest services/product-service
docker build --provenance=false -t microshop/order-service:latest services/order-service
docker build --provenance=false -t microshop/notification-service:latest services/notification-service

echo "Loading images into kind cluster '$CLUSTER_NAME'..."
kind load docker-image --name "$CLUSTER_NAME" \
  microshop/gateway:latest \
  microshop/user-service:latest \
  microshop/product-service:latest \
  microshop/order-service:latest \
  microshop/notification-service:latest

echo "Installing metrics-server (required for HPA)..."
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
if ! kubectl -n kube-system get deployment metrics-server -o jsonpath='{.spec.template.spec.containers[0].args}' | grep -q -- '--kubelet-insecure-tls'; then
  kubectl -n kube-system patch deployment metrics-server --type=json \
    -p '[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
fi

echo "Applying Kubernetes manifests..."
kubectl apply -k k8s/

echo "Waiting for rollouts..."
kubectl -n microshop rollout status statefulset/postgres --timeout=180s
kubectl -n microshop rollout status statefulset/redis --timeout=180s
kubectl -n microshop rollout status deployment/user-service deployment/product-service deployment/order-service deployment/notification-service deployment/gateway --timeout=180s

kubectl -n microshop get pods,svc,pvc,hpa
echo "Microshop is live at http://localhost:8080"
