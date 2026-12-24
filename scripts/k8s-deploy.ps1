# Builds all 5 microservice images, loads them into the local kind cluster, and deploys k8s/
$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

$ClusterName = if ($env:KIND_CLUSTER) { $env:KIND_CLUSTER } else { "microshop" }

$existing = kind get clusters 2>$null
if ($existing -notcontains $ClusterName) {
    Write-Host "Creating kind cluster '$ClusterName'..." -ForegroundColor Cyan
    kind create cluster --config k8s/kind-config.yaml
}

Write-Host "Building microservice Docker images..." -ForegroundColor Cyan
docker build --provenance=false -t microshop/gateway:latest -f services/gateway/Dockerfile .
docker build --provenance=false -t microshop/user-service:latest services/user-service
docker build --provenance=false -t microshop/product-service:latest services/product-service
docker build --provenance=false -t microshop/order-service:latest services/order-service
docker build --provenance=false -t microshop/notification-service:latest services/notification-service

Write-Host "Loading images into kind cluster '$ClusterName'..." -ForegroundColor Cyan
kind load docker-image --name $ClusterName `
    microshop/gateway:latest `
    microshop/user-service:latest `
    microshop/product-service:latest `
    microshop/order-service:latest `
    microshop/notification-service:latest

Write-Host "Installing metrics-server (required for HPA)..." -ForegroundColor Cyan
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
$msArgs = kubectl -n kube-system get deployment metrics-server -o jsonpath='{.spec.template.spec.containers[0].args}'
if ($msArgs -notmatch '--kubelet-insecure-tls') {
    kubectl -n kube-system patch deployment metrics-server --type=json -p '[{\"op\":\"add\",\"path\":\"/spec/template/spec/containers/0/args/-\",\"value\":\"--kubelet-insecure-tls\"}]'
}

Write-Host "Applying Kubernetes manifests..." -ForegroundColor Cyan
kubectl apply -k k8s/

Write-Host "Waiting for rollouts..." -ForegroundColor Cyan
kubectl -n microshop rollout status statefulset/postgres --timeout=180s
kubectl -n microshop rollout status statefulset/redis --timeout=180s
kubectl -n microshop rollout status deployment/user-service deployment/product-service deployment/order-service deployment/notification-service deployment/gateway --timeout=180s

kubectl -n microshop get pods,svc,pvc,hpa
Write-Host "`nMicroshop is live at http://localhost:8080" -ForegroundColor Green
