# Phân công công việc – Project 02: Building an SDN Overlay with OVN

**Môn học:** Mạng máy tính nâng cao – FIT, HCMUS

| MSSV | Họ tên | Vai trò chính |
|---|---|---|
| 24120070 | Vương Hữu Khang | Nhóm trưởng – Hạ tầng lab, Part 1 + Part 3, tổng hợp báo cáo |
| 24120038 | Nguyễn Phú Đạt | Part 2 (Geneve overlay) + ovn-trace |
| 24120147 | Văn Duy Thường | Part 4 (ACL) + Part 5 (DHCP, Load Balancer) |

---

## 1. Tổng quan yêu cầu đồ án

Theo file `Project Building an SDN Overlay with OVN.docx`, nhóm cần dựng mạng overlay OVN trên 3 máy Ubuntu (`central`, `host1`, `host2`) và nộp **1 file PDF** gồm:

- 5 checkpoint (kèm ảnh chụp màn hình)
- Trả lời các câu hỏi trong từng Part
- Trả lời 5 câu hỏi ôn tập (Review questions)
- File `geneve.pcap`

Thang điểm:

| Hạng mục | Điểm | Người phụ trách |
|---|---|---|
| Checkpoint 1: 3 chassis đã đăng ký, tunnel hoạt động | 10 | Khang |
| Checkpoint 2: Phân tích gói Geneve (VNI, port key ↔ tunnel_key) | 20 | Đạt |
| Checkpoint 3: Distributed routing, SNAT, DNAT | 20 | Khang |
| Checkpoint 4: Bảng test ACL, log line, rule from-lport | 20 | Thường |
| Checkpoint 5: DHCP lease, phân phối load balancing, conntrack | 15 | Thường |
| 1 output `ovn-trace --detailed` có chú thích từng stage | 15 | Đạt |

---

## 2. Môi trường lab chung

| Node | IP underlay (NIC 2 – host-only) | Vai trò OVN | Workload |
|---|---|---|---|
| central | 192.168.56.10 | NB/SB DB, ovn-northd, ovn-controller, gateway chassis | br-ex = 172.16.0.1 |
| host1 | 192.168.56.11 | ovn-controller (chassis) | vm1, vm3 |
| host2 | 192.168.56.12 | ovn-controller (chassis) | vm2, vm4 |

- Mỗi VM: Ubuntu Server 24.04 (hoặc 22.04), 2 vCPU, 2 GB RAM, 2 NIC (NAT + host-only `192.168.56.0/24`).
- Các Part chạy nối tiếp nhau (Part 4, 5 cần topology của Part 2, 3). Vì vậy **mỗi thành viên tự dựng 3 VM trên máy mình**, sau đó chạy script dựng sẵn Part 1–3 (Khang viết, để trong `scripts/`) để có cùng một trạng thái ban đầu rồi làm tiếp phần của mình.
- Giữ đúng tên node, IP, MAC, tên logical switch/port như trong đề để kết quả của 3 người khớp nhau khi ghép báo cáo.

---

## 3. Phân công chi tiết

### 3.1. Vương Hữu Khang (24120070) – Nhóm trưởng

**a) Hạ tầng và Part 1 – Install and connect OVN (Checkpoint 1 – 10đ)**

- [x] Viết hướng dẫn tạo 3 VM trên VirtualBox (NIC, IP tĩnh cho `enp0s8`) → `docs/setup-vm.md`
- [x] Step 1.1: đặt hostname, cài `ovn-central`, `ovn-host`, `openvswitch-switch`, `tcpdump`, ...
- [x] Step 1.2: mở NB DB (6641) và SB DB (6642) trên central, kiểm tra bằng `ss -ltnp`
- [x] Step 1.3: cấu hình `ovn-remote`, `ovn-encap-type=geneve`, `ovn-encap-ip`, `system-id` trên cả 3 node
- [x] Step 1.4: kiểm tra `ovn-sbctl show` (đủ 3 chassis) và `ovs-vsctl show` (có `br-int`, các port geneve)
- [x] **Checkpoint 1:** ảnh chụp `ovn-sbctl show` có đủ 3 chassis
- [x] Trả lời câu hỏi: ai tạo `br-int` và các tunnel port?
- [x] Viết đoạn "SDN mapping" (NB DB / ovn-northd / SB DB / ovn-controller ↔ application / control / data plane)

**b) Part 3 – Logical router, gateway và NAT (Checkpoint 3 – 20đ)**

- [x] Step 3.1: tạo `ls2`, `ls2-vm3`, router `lr1` với 2 port `lr1-ls1`, `lr1-ls2`; tạo `vm3` trên host1; ping vm1 → vm3 và vm3 → vm2 (kèm tcpdump trên `enp0s8`)
- [x] Step 3.2: tạo `br-ex` (172.16.0.1/24), `ovn-bridge-mappings=physnet1:br-ex` trên central
- [x] Step 3.3: tạo switch `public`, port localnet, `lr1-public` (172.16.0.100), gateway chassis = central, default route
- [x] Step 3.4: SNAT `10.0.0.0/16 → 172.16.0.100`, DNAT_and_SNAT floating IP `172.16.0.110 ↔ 10.0.1.10`
- [x] **Checkpoint 3:**
  - tcpdump trên `br-ex` cho thấy ping của vm2 đi ra với source `172.16.0.100`
  - `ping 172.16.0.110` từ central được vm1 trả lời
- [x] Trả lời câu hỏi Part 3:
  - Vì sao ping vm1 → vm3 không sinh gói Geneve? Routing diễn ra ở đâu?
  - Vì sao gói của vm2 phải qua central (trong Geneve) rồi mới NAT, không ra thẳng từ host2?
  - `ovn-sbctl lflow-list lr1 | grep -iE 'snat|dnat'`: stage nào thực hiện NAT, vì sao match `is_chassis_resident(...)`?

**c) Script dùng chung**

- [x] `scripts/part1_setup.sh` – cài đặt và kết nối OVN (tham số: tên node, IP)
- [x] `scripts/add-vm.sh` – script tạo "VM" (namespace) theo Step 2.1 của đề
- [x] `scripts/part2_3_topology.sh` – dựng nhanh ls1, ls2, lr1, public, NAT để Đạt và Thường dùng làm nền
- [x] `scripts/cleanup.sh` – theo mục Cleanup của đề

**d) Câu hỏi ôn tập**

- [x] **RQ1:** Vẽ đường đi của 1 gói ICMP từ vm2 tới 172.16.0.1: các chassis đi qua, nơi xảy ra routing, NAT, đóng gói Geneve
- [x] **RQ2:** Vì sao OVN có 2 database, ovn-northd dịch NB → SB thay vì ovn-controller đọc NB trực tiếp?

**e) Tổng hợp báo cáo**

- [x] Tạo khung báo cáo LaTeX trong `report/` (trang bìa, header/footer theo mẫu của nhóm)
- [ ] Ghép phần của 3 thành viên, thống nhất hình vẽ, đánh số hình/bảng *(chờ PR của Đạt và Thường)*
- [ ] Review chéo, xuất PDF cuối cùng và nộp kèm `geneve.pcap` *(sau khi merge đủ 3 nhánh)*

---

### 3.2. Nguyễn Phú Đạt (24120038)

**a) Part 2 – Logical switch và Geneve overlay (Checkpoint 2 – 20đ)**

- [ ] Step 2.1: kiểm thử `add-vm.sh` trên host1, host2
- [ ] Step 2.2: tạo `ls1`, `ls1-vm1`, `ls1-vm2` (addresses + port-security)
- [ ] Step 2.3: tạo `vm1` (host1), `vm2` (host2); kiểm tra port đã bind vào chassis bằng `ovn-sbctl show`
- [ ] Step 2.4: ping vm1 → vm2, chạy `tcpdump -i enp0s8 udp port 6081`, lưu `geneve.pcap` (20 gói)
- [ ] Mở `geneve.pcap` bằng Wireshark, chỉ ra:
  - outer IP `192.168.56.11 → 192.168.56.12`, UDP 6081
  - VNI
  - Geneve option class `0x0102` (OVN) chứa logical ingress/egress port key
  - inner frame `10.0.1.10 → 10.0.1.20`
- [ ] Step 2.5: đối chiếu với `ovn-sbctl list Datapath_Binding`, `list Port_Binding`, `lflow-list ls1`, `ovs-ofctl dump-flows br-int`
- [ ] **Checkpoint 2:** ảnh Wireshark mở rộng header Geneve + bảng đối chiếu VNI/port key ↔ `tunnel_key`
- [ ] Trả lời câu hỏi Part 2:
  - Vì sao Geneve option quan trọng? VXLAN thường có mang được thông tin này không?
  - Thử MTU 1500 + `ping -M do -s 1472`: hiện tượng gì, vì sao? (nhớ trả MTU về 1400)

**b) ovn-trace có chú thích (15đ)**

- [ ] Chạy `ovn-trace --detailed` cho trường hợp vm2 → vm3 TCP/2222 bị drop (sau khi Thường cài ACL ở Part 4)
- [ ] Chú thích từng stage của pipeline (ls1 ingress → lr1 → ls2 egress, stage ACL nào drop)
- [ ] (Thêm) so sánh với `ovs-appctl ofproto/trace br-int ...` để thấy logical flow ↔ OpenFlow

**c) Câu hỏi ôn tập**

- [ ] **RQ3:** So sánh OVN với OpenFlow controller (POX): ai ghi OpenFlow rule trong mỗi hệ thống? Thiết kế nào scale tốt hơn tới 1.000 hypervisor, vì sao?
- [ ] **RQ4:** Vì sao OVN mặc định dùng Geneve thay vì VXLAN? Tính năng nào của OVN sẽ hỏng nếu dùng VXLAN thuần?

**d) Báo cáo**

- [ ] Viết phần Part 2 và phần ovn-trace vào `report/`
- [ ] Đẩy `geneve.pcap` vào `captures/`

---

### 3.3. Văn Duy Thường (24120147)

**a) Part 4 – ACL làm distributed firewall (Checkpoint 4 – 20đ)**

- [ ] Step 4.1: chạy HTTP server (port 80) và `nc -lk 2222` trên vm3; kiểm tra baseline từ vm2 (curl, nc, ping đều thành công)
- [ ] Step 4.2: tạo port group `pg_web`, ACL default-deny có log (`web-deny`), allow-related cho TCP 80 và ICMP từ vm1
- [ ] Step 4.3: chạy đủ 5 test và lập bảng kết quả:

  | Test | Kết quả mong đợi |
  |---|---|
  | HTTP từ vm2 | 200 |
  | TCP 2222 từ vm2 | timeout |
  | Ping từ vm2 | 100% loss |
  | Ping từ vm1 | có reply |
  | vm3 → vm2 (chiều ra) | có reply |

- [ ] Lấy 1 dòng log `web-deny` trong `/var/log/ovn/ovn-controller.log` và conntrack (`dpctl/dump-conntrack`)
- [ ] **Checkpoint 4:** bảng 5 test + 1 dòng log + rule from-lport
- [ ] Trả lời câu hỏi Part 4:
  - Khác nhau giữa `from-lport` và `to-lport`; viết ACL from-lport trên `ls1-vm2` chặn vm2 → vm3 TCP/2222 ngay tại nguồn (và test lại)
  - Vì sao ACL của vm3 chạy trên host1 dù client ở host2? Ưu điểm so với firewall tập trung?
  - Khác nhau giữa `allow` và `allow-related`; vì sao vm3 → vm2 vẫn chạy dù có default-deny?

**b) Part 5 – Native DHCP và L4 Load Balancer (Checkpoint 5 – 15đ)**

- [ ] Step 5.1: tạo DHCP_Options cho `ls2`, port `ls2-vm4`; tạo vm4 trên host2 bằng `dhcp`, chạy `dhclient` → nhận `10.0.2.20`, default route `10.0.2.1`
- [ ] Chạy tcpdump UDP 6081 trên host2 khi dhclient chạy để chứng minh DHCP được trả lời tại chỗ
- [ ] Step 5.2: chạy 2 web backend trên vm1 ("served by vm1") và vm2 ("served by vm2")
- [ ] Step 5.3: tạo `lb-web` VIP `10.0.100.100:80`, gắn vào `ls2`; curl 10 lần từ vm4 → `sort | uniq -c`; xem conntrack DNAT
- [ ] Step 5.4 (tùy chọn): tắt backend vm2 và quan sát; nếu kịp thì làm health check
- [ ] **Checkpoint 5:** output dhclient (10.0.2.20) + kết quả `uniq -c` thấy cả 2 backend + dòng conntrack của VIP
- [ ] Trả lời câu hỏi Part 5:
  - IP do DHCP cấp lấy từ đâu? Nếu dùng dynamic address với `other_config:subnet` thì khác gì?
  - VIP 10.0.100.100 không thuộc subnet nào, vì sao vẫn chạy? Đích được rewrite ở stage nào, trên host nào?
  - Trường header nào quyết định backend? Vì sao 1 kết nối TCP luôn ở cùng 1 backend?

**c) Câu hỏi ôn tập**

- [ ] **RQ5:** Nêu 1 tính năng OVN trong lab thay thế được thiết bị mạng truyền thống và 1 rủi ro khi phân tán nó trên mọi host

**d) Báo cáo**

- [ ] Viết phần Part 4, Part 5 vào `report/`
- [ ] Viết bảng Troubleshooting các lỗi gặp phải trong quá trình làm (nếu có)

---

## 4. Tiến độ thực hiện

**Deadline nộp bài:** **23:30 ngày 13/12/2026** (11:30 PM, 13/12).

| Giai đoạn | Thời gian | Công việc | Người làm |
|---|---|---|---|
| 1 | 09/12 (chiều – tối) | Tạo 3 VM, chạy Part 1 + Part 3, viết script dùng chung, khung báo cáo LaTeX, tạo PR `khang/part1-3` | Khang (Đạt, Thường tạo sẵn 3 VM theo `docs/setup-vm.md`) |
| 2 | 10/12 – 11/12 (trưa) | Part 2 (Geneve overlay, `geneve.pcap`, Checkpoint 2) | Đạt |
| 2 | 10/12 – 11/12 (tối) | Part 4 (ACL, Checkpoint 4) + Part 5 (DHCP, LB, Checkpoint 5) | Thường |
| 3 | 12/12 (sáng – chiều) | Chạy `ovn-trace --detailed` (dựa trên ACL Part 4) + chú thích từng stage | Đạt |
| 4 | 12/12 (tối) – 13/12 (trưa) | Hoàn tất Review questions và phần báo cáo LaTeX của từng người, mở PR vào `main` | Cả nhóm |
| 5 | 13/12 (14:00 – 22:00) | Review chéo, ghép báo cáo cuối, xuất PDF + kiểm tra `geneve.pcap`, nộp trước 23:30 | Khang (cả nhóm review) |

**Review chéo:** Tất cả các thành viên còn lại trong nhóm cùng review và approve mỗi Pull Request trước khi merge vào `main`.

---

## 5. Cấu trúc repo và quy ước làm việc

```
Building-an-SDN-overlay-with-OVN/
├── PHAN_CONG.md          # file này
├── docs/                 # hướng dẫn tạo VM, ghi chú từng Part
├── scripts/              # add-vm.sh, part1_setup.sh, part2_3_topology.sh, cleanup.sh
├── captures/             # geneve.pcap và các file pcap khác
├── screenshots/          # ảnh checkpoint: cp1_*.png, cp2_*.png, ...
├── logs/                 # output lệnh (ovn-nbctl show, ovn-trace, conntrack, ...)
└── report/               # báo cáo LaTeX + PDF cuối cùng
```

- **Nhánh:** mỗi người làm trên nhánh riêng (`khang/part1-3`, `dat/part2-trace`, `thuong/part4-5`), xong thì tạo Pull Request vào `main`, các thành viên còn lại cùng review và approve rồi mới merge.
- **Commit message:** ghi rõ phần việc, ví dụ `part2: add geneve capture and tunnel_key mapping`.
- **Ảnh chụp:** đặt tên theo checkpoint, ví dụ `screenshots/cp3_snat_br-ex.png`; ảnh phải thấy rõ prompt (tên node) và lệnh đã chạy.
- **Output lệnh:** ngoài ảnh, lưu luôn output dạng text vào `logs/` để dễ chèn vào báo cáo.
- **Họp nhóm:** cập nhật tiến độ cuối mỗi giai đoạn; gặp lỗi thì báo ngay trên nhóm chat kèm output lệnh kiểm tra (xem bảng Troubleshooting trong đề).
