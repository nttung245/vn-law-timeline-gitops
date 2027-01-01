#!/usr/bin/env bash
# Dựng cụm ở máy và giao phần còn lại cho Argo CD. Chạy lại được.
set -euo pipefail
cd "$(dirname "$0")"

ARGOCD_CHART=10.21.1
CONTEXT=kind-vnlaw
k() { kubectl --context "$CONTEXT" "$@"; }

if ! kind get clusters 2>/dev/null | grep -qx vnlaw; then
  kind create cluster --config kind.yaml --wait 90s
fi

k create namespace airflow --dry-run=client -o yaml | k apply -f - >/dev/null

# Secret sinh ngẫu nhiên và chỉ nằm trong cụm. Đã có thì giữ nguyên, vì đổi mật khẩu hoặc
# fernet key sẽ làm Airflow không đọc được dữ liệu cũ.
secret() {
  local name=$1 && shift
  k -n airflow get secret "$name" >/dev/null 2>&1 || k -n airflow create secret generic "$name" "$@"
}
if ! k -n airflow get secret airflow-db >/dev/null 2>&1; then
  password=$(openssl rand -hex 24)
  secret airflow-db \
    --from-literal=password="$password" \
    --from-literal=connection="postgresql://airflow:$password@airflow-db:5432/airflow"
fi
secret airflow-fernet --from-literal=fernet-key="$(openssl rand -base64 32 | tr '+/' '-_')"
secret airflow-api --from-literal=api-secret-key="$(openssl rand -hex 32)"
secret airflow-jwt --from-literal=jwt-secret="$(openssl rand -hex 64)"

# Chứng chỉ để Airflow đăng nhập AWS, do infra/cluster-cert.sh ở repo vn-law-timeline cấp. Khác với các
# secret ở trên, phần này luôn được ghi lại, để gia hạn chứng chỉ chỉ cần chạy lại script này.
identity=${XDG_CONFIG_HOME:-$HOME/.config}/vn-law-timeline
if [ -f "$identity/config" ]; then
  k -n airflow create secret generic airflow-aws --dry-run=client -o yaml \
    --from-file="$identity/airflow.pem" --from-file="$identity/airflow.key" \
    --from-file="$identity/config" --from-file="$identity/bucket" | k apply -f - >/dev/null
else
  echo "Chưa có danh tính AWS ở $identity, nên kết quả chỉ nằm trên ổ đĩa của cụm."
fi

helm --kube-context "$CONTEXT" upgrade --install argocd argo-cd \
  --repo https://argoproj.github.io/argo-helm --version "$ARGOCD_CHART" \
  --namespace argocd --create-namespace --values argocd-values.yaml --wait --timeout 5m >/dev/null
k apply -f root-app.yaml

cat <<'TXT'
Argo CD đang tự cài phần còn lại. Theo dõi: kubectl --context kind-vnlaw -n argocd get applications

Mở giao diện, mỗi lệnh một cửa sổ terminal:
  kubectl --context kind-vnlaw -n argocd port-forward svc/argocd-server 8081:443
  kubectl --context kind-vnlaw -n airflow port-forward svc/airflow-api-server 8080:8080
Mật khẩu admin của Argo CD:
  kubectl --context kind-vnlaw -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d
TXT
