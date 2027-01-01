# vn-law-timeline-gitops

Cấu hình của cụm chạy [vn-law-timeline](https://github.com/nttung245/vn-law-timeline). Argo CD đọc
nhánh `main` của repo này và làm cho cụm giống hệt nó. Muốn đổi gì trong cụm thì sửa ở đây, không
chạy `kubectl apply` hay `helm install` bằng tay.

| Thư mục | Chứa gì |
|---|---|
| `bootstrap/` | dựng cụm kind, tạo secret, cài Argo CD và ứng dụng gốc |
| `apps/` | cấu hình dùng chung của từng ứng dụng |
| `envs/local/` | những gì chạy ở máy. Mỗi file `*.app.yaml` là một ứng dụng của Argo CD |

## Dựng cụm

Cần Docker, [kind](https://kind.sigs.k8s.io/), kubectl, Helm và khoảng 6 GB RAM trống.

```bash
./bootstrap/up.sh
kubectl --context kind-vnlaw -n argocd get applications
```

Xóa cụm: `kind delete cluster --name vnlaw`. Lệnh này xóa mọi dữ liệu trong cụm, gồm ổ đĩa
`vnlaw-data`, lịch sử chạy và nhật ký của Airflow. Khi có danh tính AWS, HTML gốc, trí nhớ và kết quả
mỗi ngày của pipeline đã nằm trên S3, nên cụm mới chạy tiếp được.

## Triển khai một thay đổi

1. Mở pull request sửa file trong `apps/` hoặc `envs/`. CI dựng thử toàn bộ cấu hình.
2. Merge. Argo CD kiểm repo khoảng 2 phút một lần rồi tự áp dụng.
3. Quay lui bằng cách revert commit.

## Secret

Không có secret nào trong git. `bootstrap/up.sh` sinh ngẫu nhiên và chỉ lưu trong cụm.

Riêng `airflow-aws`, chứng chỉ để Airflow đăng nhập AWS, được chép từ `~/.config/vn-law-timeline`. Cách
cấp và gia hạn nằm trong `infra/README.md` của repo code. Không có nó thì cụm vẫn chạy, chỉ là kết quả
không lên AWS.
