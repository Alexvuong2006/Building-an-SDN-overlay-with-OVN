# Hướng dẫn tạo 3 máy ảo Ubuntu cho Lab OVN trên VirtualBox

Tài liệu này hướng dẫn dựng nhanh 3 VM (`central`, `host1`, `host2`) có cùng cấu hình mạng để cả nhóm chạy đồng bộ các script trong `scripts/`.

---

## 1. Yêu cầu cấu hình từng VM

- **Hệ điều hành:** Ubuntu Server 24.04 LTS (Ubuntu 22.04 LTS cũng chạy tương thích).
- **Tài nguyên mỗi VM:** 2 vCPU, 2 GB RAM, 20 GB ổ cứng (dynamic).
- **Card mạng (2 NIC cho mỗi VM):**
  - **Adapter 1 (NIC 1):** `NAT` — dùng để truy cập Internet và cài gói `apt`.
  - **Adapter 2 (NIC 2):** `Host-Only Adapter` (mạng `192.168.56.0/24`) — đóng vai trò mạng **underlay** giữa 3 node.
    - Trong *Settings → Network → Adapter 2 → Advanced*, bật **Promiscuous Mode: Allow All** để tránh VirtualBox lọc gói khi bắt gói tin.

| Node | Hostname | IP Underlay (`enp0s8`) | Vai trò OVN |
|---|---|---|---|
| VM 1 | `central` | `192.168.56.10/24` | NB/SB DB, `ovn-northd`, `ovn-controller`, gateway chassis (`br-ex = 172.16.0.1`) |
| VM 2 | `host1` | `192.168.56.11/24` | `ovn-controller` (chạy `vm1`, `vm3`) |
| VM 3 | `host2` | `192.168.56.12/24` | `ovn-controller` (chạy `vm2`, `vm4`) |

---

## 2. Tạo mạng Host-Only trên VirtualBox

1. Mở VirtualBox → **File → Tools → Network Manager** → tab **Host-only Networks**.
2. Tạo (hoặc kiểm tra) mạng `vboxnet0` (trên Windows là `VirtualBox Host-Only Ethernet Adapter`):
   - IPv4 Address: `192.168.56.1`
   - IPv4 Network Mask: `255.255.255.0`
   - Có thể tắt DHCP Server để nhóm tự gán IP tĩnh cho ổn định.

---

## 3. Tạo 1 VM mẫu rồi Clone thành 3 node

1. Tạo VM đầu tiên đặt tên `central` với cấu hình mục 1, cài Ubuntu Server (bật sẵn OpenSSH Server).
2. Tắt VM `central`, sau đó **Clone** (chọn **Linked Clone** cho nhẹ đĩa, nhớ chọn **MAC Address Policy: Generate new MAC addresses for all network adapters**) thành 2 VM: `host1` và `host2`.

---

## 4. Gán IP tĩnh cho card underlay (`enp0s8`) bằng Netplan

Kiểm tra tên card mạng trên từng VM:

```bash
ip -br a
```

Thường NIC 1 là `enp0s3` (NAT) và NIC 2 là `enp0s8` (Host-Only). Nếu tên khác, thay `enp0s8` bằng tên thực tế.

Tạo file `/etc/netplan/99-underlay.yaml` trên từng VM:

**Trên `central` (`192.168.56.10`):**
```yaml
network:
  version: 2
  ethernets:
    enp0s8:
      dhcp4: no
      addresses:
        - 192.168.56.10/24
```

**Trên `host1` (`192.168.56.11`):** thay `192.168.56.10/24` bằng `192.168.56.11/24`.  
**Trên `host2` (`192.168.56.12`):** thay `192.168.56.10/24` bằng `192.168.56.12/24`.

Áp dụng cấu hình và kiểm tra:

```bash
sudo chmod 600 /etc/netplan/99-underlay.yaml
sudo netplan apply
ip -br a
```

Kiểm tra 3 node ping thông nhau qua mạng underlay:

```bash
# Từ central
ping -c 2 192.168.56.11
ping -c 2 192.168.56.12
```

---

## 5. Chạy nhanh Part 1 và dựng nền Part 2–3 bằng script

Clone repo về cả 3 node (hoặc copy thư mục `scripts/`):

```bash
git clone https://github.com/Alexvuong2006/Building-an-SDN-overlay-with-OVN.git
cd Building-an-SDN-overlay-with-OVN/scripts
chmod +x *.sh
```

**Bước 1 – Chạy Part 1 (cài và nối OVN):**
```bash
# Trên central (chạy trước để mở cổng 6641/6642)
sudo ./part1_setup.sh central

# Trên host1 và host2
sudo ./part1_setup.sh host1
sudo ./part1_setup.sh host2
```

**Bước 2 – Dựng nền topology Part 2 + Part 3** (dành cho Đạt/Thường cần môi trường sẵn để làm Part 4, Part 5, `ovn-trace`):
```bash
# Chạy trên central trước, sau đó trên host1 và host2
sudo ./part2_3_topology.sh central
sudo ./part2_3_topology.sh host1
sudo ./part2_3_topology.sh host2
```

> **Lưu ý khi chạy tiếp từ lab đã hoàn thành Part 2:** `part2_3_topology.sh` hỗ trợ chạy lại (idempotent). Trên `host1`/`host2`, nếu namespace `vm1`/`vm2` đã tồn tại và khớp cấu hình (`br-int`, `iface-id`, MAC, MTU `1400`, IP, default gateway) thì script sẽ tái sử dụng và tiếp tục tạo `vm3` mà không bị lỗi `ip netns add`. Nếu phát hiện cấu hình bị lệch (ví dụ MTU chưa trả về `1400`), script sẽ báo rõ mục lệch kèm lệnh dọn để chạy lại.

**Dọn dẹp khi cần làm lại:**
```bash
sudo ./cleanup.sh host1
sudo ./cleanup.sh host2
sudo ./cleanup.sh central
```
