#!/usr/bin/env bash
# Dựng mọi thứ Argo CD sẽ áp dụng cho envs/local, dùng đúng phiên bản chart ghi trong ứng dụng.
set -euo pipefail
cd "$(dirname "$0")/.."

version=$(sed -n 's/^ *targetRevision: \([0-9.]*\)$/\1/p' envs/local/airflow.app.yaml | head -1)
helm template airflow airflow --repo https://airflow.apache.org --version "$version" \
  --namespace airflow -f apps/airflow/values.yaml -f envs/local/airflow-values.yaml
version=$(sed -n 's/^ *targetRevision: \([0-9.]*\)$/\1/p' envs/local/metrics-server.app.yaml)
helm template metrics-server metrics-server --repo https://kubernetes-sigs.github.io/metrics-server \
  --version "$version" --namespace kube-system --set 'args={--kubelet-insecure-tls}'
for file in apps/*/manifests/*.yaml envs/local/*.app.yaml bootstrap/root-app.yaml; do
  echo "---"
  cat "$file"
done
