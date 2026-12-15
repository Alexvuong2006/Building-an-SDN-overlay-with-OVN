# Ghi chú thực nghiệm Part 1, Part 3 và Review Q1–Q2 (Vương Hữu Khang – 24120070)

Tài liệu tóm tắt nhanh kết quả chạy thực nghiệm trên cụm 3 node Ubuntu 24.04 (OVN 24.03.8, OVS 3.3.9) để các thành viên dễ review PR trước khi merge vào `main`.

## 1. Part 1 – Install and connect OVN (Checkpoint 1)

- **Script:** `scripts/part1_setup.sh`
- **Log lưu trữ:**
  - `logs/step1_2_ss.txt` (NB DB `6641`, SB DB `6642` đang LISTEN trên `central`)
  - `logs/cp1_ovn_sbctl_show.txt` (đủ 3 chassis: `central` `.10`, `host1` `.11`, `host2` `.12` với `Encap geneve`)
  - `logs/cp1_ovs_vsctl_show_host1.txt` (`br-int` và 2 tunnel `ovn-centra-0`, `ovn-host2-0`)
- **Ảnh chụp:** `screenshots/cp1_ovn_sbctl_show.png`, `screenshots/cp1_ovs_vsctl_show_host1.png`
- **Câu hỏi Part 1:** `ovn-controller` cục bộ trên mỗi node tự tạo `br-int` và các cổng tunnel Geneve dựa trên thông tin chassis trong Southbound DB.

## 2. Part 3 – Logical Router, Gateway và NAT (Checkpoint 3)

- **Script dựng nhanh Part 2 + Part 3:** `scripts/part2_3_topology.sh` (kèm `scripts/add-vm.sh` và `scripts/cleanup.sh`)
- **Kiểm chứng định tuyến phân tán (Step 3.1):**
  - `vm1` (`10.0.1.10`, `host1`) → `vm3` (`10.0.2.10`, `host1`): ping 3/3 thành công (`ttl=63`), `logs/part3_tcpdump_samehost.txt` ghi nhận **0 gói Geneve** trên `enp0s8`.
  - `vm3` (`10.0.2.10`, `host1`) → `vm2` (`10.0.1.20`, `host2`): ping 3/3 thành công (`ttl=63`), `logs/part3_tcpdump_crosshost.txt` ghi nhận **6 gói Geneve** UDP 6081 (`vni 0x1` chiều đi, `vni 0x2` chiều về).
- **Kiểm chứng SNAT & DNAT (Checkpoint 3):**
  - **SNAT:** `vm2` (`10.0.1.20`, `host2`) ping `172.16.0.1` (`br-ex` trên `central`) → thành công 3/3 (`ttl=63`); `logs/cp3_tcpdump_brex_snat.txt` xác nhận gói đi ra mang IP nguồn **`172.16.0.100`**.
  - **DNAT (Floating IP):** `central` ping `172.16.0.110` → thành công 3/3 (`ttl=63`); `logs/cp3_tcpdump_vm1_dnat.txt` trên `vm1` (`host1`) xác nhận `vm1` trực tiếp nhận `172.16.0.1 > 10.0.1.10` (cùng ICMP `id 1253`) và trả lời.
- **Logical flows NAT (`logs/part3_lflow_nat.txt`):**
  - Ingress: `lr_in_unsnat` (table 4), `lr_in_dnat` (table 7).
  - Egress: `lr_out_undnat` (table 1), `lr_out_post_undnat` (table 2), `lr_out_snat` (table 3), `lr_out_post_snat` (table 4).
  - Tất cả đều match `is_chassis_resident("cr-lr1-public")` nên chỉ chạy trên gateway chassis `central`.
- **Ảnh chụp:** `screenshots/cp3_distributed_routing.png`, `screenshots/cp3_snat_br_ex.png`, `screenshots/cp3_dnat_floating_ip.png`

## 3. Khung báo cáo LaTeX & Review Q1–Q2

- `report/main.tex` + `report/HCMUS.jpg`: khung báo cáo LaTeX chuẩn FIT-HCMUS chia file theo từng thành viên trong `report/sections/` để tránh xung đột khi merge.
- Phần của Khang đã hoàn chỉnh: `report/sections/part1.tex`, `report/sections/part3.tex`, `report/sections/review_q1_q2.tex` (kèm sơ đồ TikZ cho RQ1).
- Các file placeholder sẵn cho đồng đội: `part2.tex`, `ovn_trace.tex` (Đạt); `part4.tex`, `part5.tex` (Thường); `review_q3_q5.tex` (Đạt & Thường).
