#!/bin/bash
set -e

echo "Starting Docker daemon..."
dockerd &

until docker info >/dev/null 2>&1; do
  sleep 2
done

echo "Creating k3d cluster..."
k3d cluster create wiki \
  --servers 1 \
  --agents 0 \
  -p "8080:80@loadbalancer"

echo "Installing ingress-nginx..."
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/cloud/deploy.yaml

echo "Waiting for ingress-nginx..."
kubectl wait --namespace ingress-nginx \
  --for=condition=Available deployment/ingress-nginx-controller \
  --timeout=300s

echo "Building FastAPI image..."
docker build -t wiki-service ./wiki-service

echo "Importing image into k3d..."
k3d image import wiki-service -c wiki

echo "Installing Helm chart..."
helm install wiki ./wiki-chart \
  --set fastapi.image_name=wiki-service

echo "Waiting for FastAPI..."
kubectl wait --for=condition=Available deployment/fastapi --timeout=300s

echo "======================================"
echo "CLUSTER READY"
echo "Access: http://localhost:8080"
echo "======================================"

tail -f /dev/null

