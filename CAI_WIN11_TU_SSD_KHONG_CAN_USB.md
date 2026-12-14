# Hướng Dẫn Cài Windows 11 Trực Tiếp Từ SSD / NVMe (Không Cần USB, Không Ventoy)

Phương pháp cài Windows 11 24H2/25H2 **trực tiếp từ một phân vùng FAT32 ngay trên ổ cứng SSD/NVMe** đang chạy Linux (Ubuntu/Debian/Arch/Fedora...) — **nhanh hơn USB 50–100 lần và triệt tiêu 100% lỗi USB/Ventoy đòi driver (`Install driver to show hardware`)**.

---

## 1. Tại sao cách này tốt hơn hẳn USB / Ventoy?
- **Tốc độ cực nhanh**: Boot WinPE chỉ mất ~3 giây, bung Windows 11 xong trong ~2–4 phút trên NVMe Gen3/Gen4.
- **Không còn lỗi USB & Ventoy**: Tránh hoàn toàn tình trạng USB 2.0 giá rẻ rớt tốc độ, rút sớm khi Linux `Dirty` page cache chưa xả hết (gây hỏng GPT/exFAT), hoặc lỗi Ventoy mất đường dẫn ISO trên Windows 11 24H2/25H2.
- **Tích hợp sẵn thành bộ cài cứu hộ offline**: Sau khi cài xong, bạn có thể ẩn dòng cài khỏi GRUB (giữ lại phân vùng `~9.5–10 GB`) để sau này bất cứ lúc nào cần cài lại Windows hay vào WinPE cứu hộ đều bật lại trong 1 giây mà không cần đi mượn USB.

---

## 2. Cơ chế kỹ thuật (Tại sao boot được từ SSD mà không cần USB?)
1. Chuẩn **UEFI** đọc được trực tiếp mọi phân vùng **FAT32** trên ổ **GPT**, không phân biệt USB hay SSD nội bộ.
2. Bên trong file ISO Windows 11 gốc của Microsoft:
   - `efi/boot/bootx64.efi` là bootloader gốc `bootmgfw.efi` có chữ ký số Microsoft.
   - `efi/microsoft/boot/bcd` sử dụng đường dẫn tương đối `[boot]\sources\boot.wim` và `\boot\boot.sdi` → hễ được gọi từ phân vùng nào thì tự động nạp WinPE từ **chính phân vùng đó**.
3. Vì `sources/install.wim` của Windows 11 24H2/25H2 nặng ~6–7.5 GB (vượt giới hạn 4 GB/file của FAT32), ta dùng **`wimlib-imagex split`** chia nhỏ thành `install.swm`, `install2.swm`, `install3.swm` (mỗi file `3800 MB`). Trình cài đặt Windows hỗ trợ định dạng `.swm` gốc 100% không cần can thiệp ISO.
4. **Điểm mấu chốt bắt buộc**: Phân vùng cài đặt `WIN11_SETUP` phải mang mã loại GPT **`0700` (`Microsoft basic data`)** — **KHÔNG đặt mã `EF00` (`EFI System`)** để trình cài đặt Windows không bị nhầm lẫn phân vùng EFI chính (`p1`) khi ghi bootloader!

---

## 3. Quy trình thực hiện áp dụng cho MỌI máy Linux (UEFI + GPT)

### Bước 1 — Cài công cụ cần thiết trên Ubuntu / Debian
```bash
sudo apt update
sudo apt install -y wimtools dosfstools gdisk rsync gparted
```

### Bước 2 — Tạo vùng trống cho Windows & 1 phân vùng `WIN11_SETUP` (10 GB FAT32)
Mở **GParted** (hoặc dùng `sgdisk` / `parted`) trên ổ SSD đích (ví dụ `/dev/nvme0n1`):
1. Thu nhỏ phân vùng trống để tạo ra khoảng trống đủ cho Windows (khuyên **từ 100 GB trở lên**).
2. Ở **phần cuối** của khoảng trống đó, tạo 1 phân vùng **`10 GB` (10240 MiB)**:
   - File system: **`fat32`**
   - Label: **`WIN11_SETUP`**
   - Flag/Type: để mặc định **`msftdata` / `0700`** (**KHÔNG** tích cờ `esp` / `boot`!).
3. Giữ toàn bộ phần trống phía trước (**`Unallocated Space`**) để cài ổ `C:` Windows 11.
4. Bấm **Apply** trong GParted. Ghi nhớ tên phân vùng vừa tạo (ví dụ `/dev/nvme0n1p7`, kiểm tra bằng `lsblk -o NAME,SIZE,FSTYPE,LABEL,UUID`).

### Bước 3 — Chép ISO Windows 11 & tách `install.wim` lên phân vùng `WIN11_SETUP`
Thay `/duong/dan/Win11.iso` và `/dev/nvme0n1pX` bằng đường dẫn & tên phân vùng `WIN11_SETUP` thực tế của máy bạn:
```bash
ISO_PATH="/duong/dan/Win11_x64.iso"
SETUP_PART="/dev/nvme0n1pX"

sudo mkdir -p /mnt/win11_iso /mnt/win11_setup
sudo mount -o loop,ro "$ISO_PATH" /mnt/win11_iso
sudo mount -o umask=000 "$SETUP_PART" /mnt/win11_setup

# Copy toàn bộ file trừ install.wim (bỏ perms/owner để không báo lỗi trên FAT32)
sudo rsync -rltD --no-perms --no-owner --no-group --info=progress2 \
  --exclude='sources/install.wim' \
  /mnt/win11_iso/ /mnt/win11_setup/

# Tách install.wim (>4GB) thành các file .swm 3800 MB chuẩn Microsoft
sudo wimlib-imagex split /mnt/win11_iso/sources/install.wim /mnt/win11_setup/sources/install.swm 3800

# Xả sạch bộ đệm và kiểm tra file boot
sync
ls -lh /mnt/win11_setup/efi/boot/bootx64.efi \
       /mnt/win11_setup/efi/microsoft/boot/bcd \
       /mnt/win11_setup/boot/boot.sdi \
       /mnt/win11_setup/sources/boot.wim \
       /mnt/win11_setup/sources/install*.swm

sudo umount /mnt/win11_setup /mnt/win11_iso
sudo rmdir /mnt/win11_setup /mnt/win11_iso
```
*(Nếu ISO tải về dùng `sources/install.esd` nhỏ hơn 4 GB thì chỉ cần copy thẳng toàn bộ bằng `rsync` mà không cần bước `wimlib-imagex split`).*

### Bước 4 — Thêm dòng boot 1-click vào menu GRUB
Bạn có thể chạy ngay script tự động đi kèm trong kho này:
```bash
sudo bash scripts/enable_nvme_installer_grub.sh
```
Hoặc tạo thủ công `/etc/grub.d/42_win11_nvme_installer` (thay `XXXX-XXXX` bằng UUID từ lệnh `sudo blkid -s UUID -o value /dev/nvme0n1pX`):
```bash
#!/bin/sh
exec tail -n +3 $0
menuentry ">>> CAI WINDOWS 11 (Tu SSD NVMe - Khong can USB) <<<" {
    insmod part_gpt
    insmod fat
    search --no-floppy --fs-uuid --set=root XXXX-XXXX
    chainloader /efi/boot/bootx64.efi
}
```
Sau đó cấp quyền thực thi và cập nhật GRUB:
```bash
sudo chmod +x /etc/grub.d/42_win11_nvme_installer
sudo sed -i 's/^GRUB_TIMEOUT_STYLE=.*/GRUB_TIMEOUT_STYLE=menu/' /etc/default/grub
sudo sed -i 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=10/' /etc/default/grub
sudo update-grub
```

### Bước 5 — *(Tùy chọn)* Thêm thêm 1 đường dự phòng thẳng vào UEFI BIOS Boot Menu
Phòng trường hợp GRUB trên một số máy kén `chainloader`, thêm trực tiếp vào NVRAM BIOS (thay `X` bằng số thứ tự phân vùng `WIN11_SETUP`):
```bash
sudo efibootmgr -c -d /dev/nvme0n1 -p X -L "Cai Windows 11 (NVMe)" -l '\efi\boot\bootx64.efi'
```

### Bước 6 — Khởi động lại & Cài đặt Windows 11
1. **Rút hết USB thừa / thiết bị ngoại vi không cần thiết** → **Restart**.
2. Ở menu đen **GRUB**, chọn **`>>> CAI WINDOWS 11 (Tu SSD NVMe - Khong can USB) <<<`** → nhấn **Enter**.
3. Trong màn hình chọn ổ cài Windows:
   - Chọn đúng vùng **`Unallocated Space`** (phía trước phân vùng `WIN11_SETUP`) → bấm **Next**.
   - **KHÔNG xóa phân vùng `WIN11_SETUP` (10 GB)** trong lúc đang cài vì bộ cài đang đọc file từ chính nó!
   - *(Mẹo cho Win 11 24H2/25H2 Dual-Boot: nên chọn **`Previous version of Setup`** ở màn hình đầu nếu bộ cài mới báo lỗi phân vùng).*
4. Sau khi cài Windows 11 xong xuôi, bấm phím Boot Menu (`F11`/`F12`/`F8`) quay lại Ubuntu và chạy:
   ```bash
   sudo bash scripts/fix_grub_dualboot.sh
   ```
   Script sẽ tự động gỡ dòng bộ cài tạm khỏi GRUB & NVRAM, đưa Ubuntu lên đầu `BootOrder`, và thêm **`Windows Boot Manager`** vào menu chọn song song!

---

## 4. Lưu ý an toàn quan trọng
- **Không dùng `rsync -a` trên FAT32**: FAT32 không hỗ trợ quyền POSIX/symlink; luôn dùng `rsync -rltD --no-perms --no-owner --no-group` để tránh lỗi mã thoát `23`.
- **Không đổi loại phân vùng `WIN11_SETUP` thành `EFI System (EF00)`**: Giữ `0700` (`Microsoft basic data`) để Windows Setup ghi BCD đúng vào phân vùng EFI 100 MB gốc.
- **Nếu gặp lỗi treo 1 chấm trắng / boot loop sau pha 1 trên main HUANANZHI / LGA1700**: Xem ngay **[Case 1 trong TROUBLESHOOTING_KNOWLEDGE_BASE.md](./TROUBLESHOOTING_KNOWLEDGE_BASE.md#case-1--treo-cứng-1-chấm-trắng-dot-1-freeze--tắt-hẳn-nguồn--boot-loop-ngay-sau-pha-1)** và dùng `scripts/FIX_DOT1_WINPE.cmd` ngay trong WinPE!
