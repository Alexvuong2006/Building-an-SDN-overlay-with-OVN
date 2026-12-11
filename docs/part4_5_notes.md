# Bàn giao Part 4 và Part 5

Văn Duy Thường (24120147) · Building an SDN Overlay with OVN

## Ghép vào repo nhóm

| Tệp trong gói | Cách ghép |
|---|---|
| `report/sections/part4_thuong.tex`, `report/sections/part5_thuong.tex` | Thêm hai section mới của Thường vào `report/sections/`. |
| `report/sections/review_q5_thuong.tex` | Thêm section riêng cho Câu 5 vào `report/sections/`. |
| `scripts/part4_acl.sh`, `scripts/part5_dhcp_lb.sh` | Chép vào `scripts/` của repo. Hai script chạy trên `central` sau khi dựng Part 1–3. |
| `docs/part4_5_notes.md` | Giữ cùng bộ script để chạy lại và đối chiếu minh chứng. |

Commit sáu file mới trên nhánh `thuong/part4-5` để Đạt review. Dùng `git diff --cached --name-status` để kiểm tra các file vừa stage hiển thị trạng thái `A`.

Khi ghép báo cáo sau khi các nhánh liên quan đã được nhập, nhóm trưởng trỏ hai mục Part 4 và Part 5 trong `report/main.tex` lần lượt tới `\input{sections/part4_thuong}` và `\input{sections/part5_thuong}`. Ở mục Câu 5, chèn `\input{sections/review_q5_thuong}` trong bản tích hợp. Khung của Khang dùng gói `vietnam` với pdfLaTeX và có sẵn `tabularx`, `graphicx`, `hyperref` cùng style `termstyle`.

Chèn kết quả thực tế vào các bảng để nhóm trưởng ghép PDF. Đạt phụ trách `geneve.pcap` của Part 2 và phần `ovn-trace --detailed`.

## Chạy Part 4

Kiểm tra `vm1`, `vm2` và `vm3` đã bind đúng chassis. Trên `host1`, mở hai terminal và giữ từng dịch vụ chạy.

```bash
# host1, terminal A
mkdir -p /tmp/ovn-web3
printf 'served by vm3\n' > /tmp/ovn-web3/index.html
sudo ip netns exec vm3 python3 -m http.server 80 --directory /tmp/ovn-web3
```

```bash
# host1, terminal B
sudo ip netns exec vm3 nc -lk 2222
```

Chạy nhóm lệnh sau trên `host2` trước khi áp ACL và lưu baseline. HTTP phải trả 200, TCP/2222 kết nối được và ping có reply.

```bash
# host2
sudo ip netns exec vm2 curl --noproxy '*' -sS -m 3 -o /dev/null \
  -w '%{http_code}\n' http://10.0.2.10/
sudo ip netns exec vm2 nc -zv -w 3 10.0.2.10 2222
sudo ip netns exec vm2 ping -c 2 -W 1 10.0.2.10
```

```bash
# central, từ gốc thư mục repo chứa scripts/
sudo bash scripts/part4_acl.sh setup
```

Lặp ba lệnh trên `host2` để lấy kết quả sau ACL. Tiếp theo chạy hai lệnh ping, xem log và lấy conntrack.

```bash
# host1
sudo ip netns exec vm1 ping -c 2 -W 1 10.0.2.10
sudo ip netns exec vm3 ping -c 2 -W 1 10.0.1.20
sudo grep 'web-deny' /var/log/ovn/ovn-controller.log | tail -5
sudo ovs-appctl dpctl/dump-conntrack | grep '10\.0\.2\.10'
```

```bash
# central
sudo bash scripts/part4_acl.sh source-on
```

```bash
# host2
sudo ip netns exec vm2 nc -zv -w 3 10.0.2.10 2222
sudo grep 'vm2-deny-2222' /var/log/ovn/ovn-controller.log | tail -5
```

Lưu dòng `vm2-deny-2222` mới trên `host2`. Sau đó gỡ chính luật thử này để Đạt trace được tới ACL đích. Nếu cần tái hiện trên lab riêng, Đạt chỉ cần chạy chế độ `setup` sau Part 3.

```bash
# central
sudo bash scripts/part4_acl.sh source-off
sudo ovn-nbctl acl-list pg_web
```

## Chạy Part 5

```bash
# central
sudo bash scripts/part5_dhcp_lb.sh dhcp
```

Ở lần chạy lại, chế độ `dhcp` giữ bản ghi DHCP đã gắn vào cổng và in thông số để đối chiếu. Router và server ID phải là `10.0.2.1`, CIDR là `10.0.2.0/24`, server MAC là `00:00:00:00:ff:02`, lease là 3600 giây.

Tạo `vm4` một lần trên `host2` bằng script dùng chung của Khang. Nếu bạn đã chép script vào thư mục home, thay `scripts/add-vm.sh` bằng `"$HOME/add-vm.sh"`.

```bash
# host2
sudo bash scripts/add-vm.sh vm4 ls2-vm4 00:00:00:00:02:20 dhcp
```

Mở hai terminal trên `host2` để bắt gói cùng lúc. Đổi `enp0s8` thành tên NIC mang `192.168.56.12` nếu cần.

```bash
# host2, terminal A
sudo tcpdump -ni enp0s8 -s 0 -w /tmp/cp5_host2_geneve.pcap 'udp port 6081'
```

```bash
# host2, terminal B
sudo ip netns exec vm4 tcpdump -ni vm4 -vv 'udp and (port 67 or port 68)'
```

```bash
# host2, terminal C
sudo ip netns exec vm4 dhclient -4 -1 -v \
  -pf /run/dhclient-vm4.pid -lf /var/lib/dhcp/dhclient-vm4.leases vm4
sudo ip netns exec vm4 ip -br -4 addr show dev vm4
sudo ip netns exec vm4 ip route
```

Lưu capture cùng thời điểm. Trong Wireshark, lọc pcap underlay bằng `geneve && (udp.port == 67 || udp.port == 68)`. Đối chiếu capture bên trong `vm4` với bộ lọc này.

```bash
# host1
mkdir -p /tmp/ovn-web1
printf 'served by vm1\n' > /tmp/ovn-web1/index.html
sudo ip netns exec vm1 python3 -m http.server 80 --directory /tmp/ovn-web1
```

```bash
# host2, giữ terminal này chạy
mkdir -p /tmp/ovn-web2
printf 'served by vm2\n' > /tmp/ovn-web2/index.html
sudo ip netns exec vm2 python3 -m http.server 80 --directory /tmp/ovn-web2
```

```bash
# host2, terminal khác
sudo ip netns exec vm4 curl --noproxy '*' -fsS -m 3 http://10.0.1.10/
sudo ip netns exec vm4 curl --noproxy '*' -fsS -m 3 http://10.0.1.20/
```

```bash
# central, khi cả hai backend trả về đúng nội dung
sudo bash scripts/part5_dhcp_lb.sh lb
sudo ovn-sbctl lflow-list ls2 | grep '10\.0\.100\.100'
```

```bash
# host2
for i in $(seq 1 10); do
  sudo ip netns exec vm4 curl --noproxy '*' -fsS -m 3 http://10.0.100.100/ \
    || printf 'FAIL\n'
done | sort | uniq -c

sudo ovs-appctl dpctl/dump-conntrack | grep '10\.0\.100\.100'
```

Nếu cả 10 kết nối đều thành công nhưng bảng chỉ thấy một backend, thử lại với 30 kết nối và ghi đúng số phép thử. Sau khi có đủ minh chứng, có thể thử ngắt backend `vm2`, đếm số lần lỗi thực tế rồi khởi động lại server. Đây là bước tùy chọn.

## Minh chứng cần thêm trước khi nhóm ghép PDF

| Checkpoint | Minh chứng | Tên tệp gợi ý trong repo nhóm |
|---|---|---|
| 4 | Baseline HTTP, TCP/2222 và ICMP trên `host2` | `logs/cp4_baseline.txt` |
| 4 | Bảng năm test sau ACL, thấy rõ lệnh và máy chạy | Điền bảng trong `part4_thuong.tex`, lưu ảnh `screenshots/cp4_tests.png` và output hai host vào `logs/` |
| 4 | Dòng drop `web-deny` và dòng conntrack của lưu lượng được phép trên `host1` | `logs/cp4_web-deny.txt`, `logs/cp4_conntrack.txt` |
| 4 | Output `acl-list ls1` và dòng drop `vm2-deny-2222` mới trên `host2` | `logs/cp4_acl_ls1.txt`, `logs/cp4_from-lport_host2.txt` |
| 5 | Lease `10.0.2.20`, IP/prefix và default route | `logs/cp5_dhclient.txt`, `screenshots/cp5_dhcp.png` |
| 5 | Capture DHCP trong namespace và pcap underlay cùng khoảng thời gian | `logs/cp5_dhcp_vm4_capture.txt`, `captures/cp5_host2_geneve.pcap` |
| 5 | Bảng đếm hai backend, logical flow của VIP và dòng conntrack | `logs/cp5_lb_counts.txt`, `logs/cp5_lb_lflow.txt`, `logs/cp5_lb_conntrack.txt`, `screenshots/cp5_lb.png` |

Các dòng log đưa vào báo cáo có thể trích ở tệp ngắn theo đúng tên trên. Giữ output rộng hơn trong `logs/` nếu cần đối chiếu. Nếu gặp lỗi, điền bảng Troubleshooting bằng sự kiện đã quan sát. Khi đủ minh chứng, điền các bảng và bỏ những dòng giữ chỗ trong hai section trước khi nhóm xuất PDF.

Tài liệu lệnh [ovn-nbctl](https://www.ovn.org/support/dist-docs/ovn-nbctl.8.html) và [logical flows OVN](https://docs.ovn.org/en/latest/ref/ovn-logical-flows.7.html).
