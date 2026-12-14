# SOP Cài Đặt Dual-Boot Windows 11 25H2 + Ubuntu 26.04 (HUANANZHI B760M-D4)

Tài liệu quy trình chuẩn đã được kiểm chứng thực tế **100% thành công** trên phần cứng thực tế — dùng làm cẩm nang dự phòng để cài lại Windows 11 bất kỳ lúc nào mà **không mất Ubuntu và không mất dữ liệu ổ `luu file`**.

---

## 1. Thông số phần cứng & Sơ đồ phân vùng chuẩn

### Cấu hình máy (Đã xác minh)
| Thành phần | Thông số thực tế | Lưu ý kỹ thuật |
| :--- | :--- | :--- |
| **Mainboard** | `HUANANZHI B760M-D4 V2.0` | AMI BIOS `5.27` (`03/06/2024`), microcode gốc `0x115`, `EFI v2.8` |
| **CPU** | `Intel Core i5-14400F` (10C/16T) | **Không có iGPU** — dây màn hình bắt buộc cắm vào GPU rời |
| **GPU** | `NVIDIA GeForce RTX 3060 12GB` | Colorful, vBIOS `94.06.25.00.B1`, hỗ trợ `Above 4G` + `Re-Size BAR` |
| **RAM** | `2 × 16 GB DDR4 A-DATA XPG` (`AX4U320016G16A-BW50`) | Để mặc định `2667 MT/s (1.2V)` trong lúc cài Win để ổn định tuyệt đối |
| **SSD (Disk 0)** | `Crucial P3 Plus 1TB NVMe` (`CT1000P3PSSD8`, fw `P9CR413`) | Chuẩn **GPT**, DRAM-less (HMB 64 MB), Intel VMD = **Disabled** |
| **Ngoại vi đặc biệt** | `VEIKK VK640` (bảng vẽ USB) | **Bắt buộc rút tạm** trong suốt quá trình cài Win & chạy script WinPE |

### Sơ đồ phân vùng trên `nvme0n1` (Disk 0 — GPT)
> **QUY TẮC VÀNG**: **TUYỆT ĐỐI KHÔNG DELETE / KHÔNG FORMAT** các phân vùng ngoài Windows (`p3`)!

| Phân vùng (Linux) | Dung lượng | Định dạng | Nhãn / Vai trò | Thao tác khi cài lại Win |
| :--- | :---: | :---: | :--- | :--- |
| `nvme0n1p1` | `100.0 MB` | FAT32 | **EFI System** (`/boot/efi` chung Ubuntu + Win) | **GIỮ NGUYÊN** |
| `nvme0n1p2` | `16.0 MB` | MSR | Microsoft Reserved Partition | **GIỮ NGUYÊN** |
| `nvme0n1p3` | **`233.6 GB`** *(~234.5 GB trước khi tách WinRE)* | NTFS | **Windows 11 (`C:`)** | **CHỈ FORMAT PHÂN VÙNG NÀY** |
| `nvme0n1p4` | `973 MB` | NTFS | Windows Recovery Environment (WinRE) | Giữ nguyên *(tự tạo sau lần cài đầu)* |
| `nvme0n1p5` | `9.5 GB` | FAT32 | **`WIN11_SETUP`** (bộ cài Win 11 25H2 tích hợp sẵn trên NVMe, UUID `B296-4BCD`) | **GIỮ NGUYÊN** |
| `nvme0n1p6` | `200.0 GB` | NTFS | **`luu file`** (dữ liệu dùng chung Win & Ubuntu) | **GIỮ NGUYÊN** |
| `nvme0n1p7` | `55.9 GB` | ext4 | **Ubuntu `/`** | **GIỮ NGUYÊN** |
| `nvme0n1p8` | `431.5 GB` | ext4 | **Ubuntu `/home`** | **GIỮ NGUYÊN** |

*(Lưu ý: Trước khi Windows 11 tự tạo phân vùng WinRE `973 MB`, số thứ tự trong WinPE hiển thị là `Partition 3` = `234.5 GB`, `Partition 4` = `9.5 GB WIN11_SETUP`, `Partition 5` = `200 GB luu file`, `Partition 6` = `55.9 GB`, `Partition 7` = `431.5 GB`. Sau khi đã cài Win 1 lần có thêm `973 MB WinRE`, luôn nhận diện theo **đúng dung lượng `~233.6 GB`**!)*

---

## 2. Nguyên nhân gốc rễ lỗi treo 1 chấm trắng (Dot-1 Freeze) & Boot Loop

1. **Xung đột VBS / HVCI / Hypervisor + `DMAR/x2APIC` với BIOS HUANANZHI**:
   - Windows 11 25H2 tự động ép bật `EnableVirtualizationBasedSecurity = 1`, `HypervisorEnforcedCodeIntegrity = 1`, `RequireMicrosoftSignedBootChain = 1`, và `AutoReboot = 1` ngay lần khởi động đầu tiên.
   - Mainboard `HUANANZHI B760M-D4` (`AMI 5.27`, `03/06/2024`) dùng bảng `DMAR` (VT-d / x2APIC IRQ Remapping, không có `RMRR`) và microcode gốc rất cũ (`0x115` so với `0x133` trên Ubuntu).
   - Khi `winload.efi` gọi `hvloader.efi` nạp nhân Windows, hệ thống gặp **triple-fault** → **tắt hẳn nguồn (cold reboot) rồi bật lại**, rơi vào boot loop hoặc **treo cứng ở logo HUANANZHI kèm đúng 1 chấm trắng không xoay**.
2. **CPU C-States trên BIOS HUANANZHI**:
   - Chế độ tiết kiệm điện `C states` kết hợp microcode gốc `0x115` gây sụt áp/đứng cứng trong pha khởi tạo driver đầu tiên.
3. **HMB trên SSD Crucial P3 Plus (DRAM-less)**:
   - Windows 11 24H2/25H2 cấp phát HMB 64 MB mặc định có thể gây treo/BSOD nếu chưa giới hạn `HmbAllocationPolicy`.
4. **Đặc thù BIOS HUANANZHI cần nhớ**:
   - Hai mục **`Re-Size BAR Support`** và **`Above 4G Decoding`** (trong `Chipset → System Agent (SA) Configuration`) sẽ **tự động bật lại `Enabled`** khi chạy thuần UEFI (`CSM = Disabled`) vì BIOS map cả USB/Audio/ME/GPU lên địa chỉ 64-bit. **KHÔNG cần cố tắt 2 mục này.**
   - **TUYỆT ĐỐI KHÔNG bấm `Restore Factory Keys` / `Reset to Setup Mode`** trong mục Secure Boot (sẽ xóa mất khóa `Microsoft UEFI CA 2023` đã nạp sẵn trong NVRAM).

---

## 3. Quy trình chuẩn 4 giai đoạn để cài lại Windows 11 (không mất Ubuntu)

### Tiền bước (chỉ cần làm nếu bộ cài NVMe đang ẩn khỏi menu GRUB)
Từ Ubuntu mở Terminal chạy:
```bash
sudo bash /home/phuc/win11-dualboot-huananzhi/scripts/enable_nvme_installer_grub.sh
```
*(Tự động bật lại dòng `>>> CAI WINDOWS 11 25H2 (Tu SSD NVMe - Khong can USB) <<<` trong menu GRUB).*

---

### Giai đoạn A — Chuẩn bị & Cài đặt từ NVMe (không cần USB)
1. **Rút sạch bảng vẽ `VEIKK VK640` và mọi USB thừa** (chỉ giữ bàn phím, chuột, dây mạng).
2. Khởi động lại máy → ở menu đen **GRUB**, chọn:
   - **`>>> CAI WINDOWS 11 25H2 (Tu SSD NVMe - Khong can USB) <<<`**
3. Nếu hiện bảng hỏi *"It looks like you started an upgrade..."* → chọn **`No`** để cài sạch (Clean Install).
   - *Mẹo*: Nếu bộ cài mới 25H2 báo lỗi chọn phân vùng, quay lại màn hình *"Select setup option"* và bấm **`Previous version of Setup`** ở góc dưới.
4. Tại màn hình chọn ổ đĩa:
   - Chọn đúng **`Disk 0 Partition 3`** (dung lượng **`233.6 GB`** hoặc **`234.5 GB`**) → bấm **`Format`** → bấm **`Next`**.
   - **KHÔNG đụng** vào `100 MB` (EFI), `16 MB` (MSR), `973 MB` (WinRE), `9.5 GB` (`WIN11_SETUP`), `200 GB` (`luu file`), `55.9 GB` (`/`), `431.5 GB` (`/home`).

---

### Giai đoạn B — Vá lỗi BCD & Registry ngay trong WinPE (BẮT BUỘC trước khi Win boot lần đầu)
1. Khi Windows cài xong pha chép file và tự restart → ở menu đen **GRUB**, chọn lại dòng **`>>> CAI WINDOWS 11 25H2 (Tu SSD NVMe - Khong can USB) <<<`** để vào lại WinPE.
2. Ngay màn hình đầu tiên của WinPE, bấm **`Shift + F10`** mở cửa sổ đen CMD và chạy đúng 1 dòng lệnh:
   ```cmd
   for %i in (C D E F G H) do @if exist %i:\FIX_DOT1_WINPE.cmd %i:\FIX_DOT1_WINPE.cmd
   ```
   *(Script tự tắt `hypervisorlaunchtype off`, `x2apicpolicy disable`, tắt VBS/HVCI/RequireMicrosoftSignedBootChain, tắt `HmbAllocationPolicy = 0`, tắt `AutoReboot = 0`, bật `sos on` + `bootlog yes`).*
3. Chờ hiện **`[OK] HOAN TAT SUA BCD + REGISTRY WINDOWS 11!`** → bấm phím bất kỳ → gõ:
   ```cmd
   wpeutil reboot
   ```

---

### Giai đoạn C — Cấu hình chuẩn BIOS HUANANZHI B760M-D4 (`Delete`)
Bấm liên tục **`Delete`** khi máy khởi động lại và kiểm tra/chỉnh đúng các mục đã xác minh:
1. **`Advanced` → `CSM Configuration` → `CSM Support`** = **`Disabled`**
2. **`Advanced` → `CPU Advanced Power Management` → `C states`** = **`Disabled`** *(giữ nguyên `Microcode 104` = `Disabled`)*
3. **`Chipset` → `System Agent (SA) Configuration` → `VT-d`** = **`Disabled`** *(để nguyên `Above 4G` & `Re-Size BAR` = `Enabled`)*
4. **`Boot` → `Boot Option #1`** = **`Windows Boot Manager (CT1000P3PSSD8)`** *(tạm ưu tiên Win để chạy xong OOBE)*
5. Dùng chuột sang tab **`Save & Exit`** → **`Save Changes and Reset`** → **`Yes`**.

---

### Giai đoạn D — Vượt OOBE & Hoàn thiện Dual-Boot sau khi vào Desktop
1. Nếu màn hình xanh chọn hệ điều hành hiện 2 dòng *"Windows 11 On volume 3"* (do cài đè) → chọn **dòng trên cùng**.
2. Nếu OOBE báo mất mạng (*"Oops, you've lost internet connection"*) → bấm **`Shift + F10`**, gõ `start ms-cxh:localonly` (hoặc rút mạng gõ `oobe\bypassnro`) để tạo tài khoản Local; nếu đã báo *"Network Connected"* thì bấm **Next** bình thường.
3. Khi đã vào **Desktop Windows 11**:
   - Mở ổ **`luu file`** → chuột phải **`FIX_SAU_KHI_CAI_WIN11.bat`** → **`Run as administrator`** (tắt Fast Startup tránh khóa ổ `luu file`, đồng bộ giờ UTC với Ubuntu, cấu hình HMB `= 2` cho Crucial P3 Plus, tắt màn hình chữ boot `sos`).
   - Chạy **Windows Update** đầy đủ (cập nhật microcode cho i5-14400F + driver chipset) + cài driver **NVIDIA RTX 3060**.
   - Cắm lại bảng vẽ **VEIKK VK640** và cài driver VEIKK.
   - Bấm **`Win + R`** → gõ `msconfig` → tab **Boot** → xóa dòng `Windows 11` thừa (dòng **không** có chữ `Current OS`).
4. **Khôi phục menu chọn song song GRUB (mặc định Ubuntu)**:
   - Restart → bấm **`F11`** (hoặc `F7`) → chọn **`Ubuntu`**.
   - Mở Terminal chạy:
     ```bash
     sudo bash /home/phuc/fix_grub_dualboot.sh
     ```
   - Xong! Mỗi lần bật máy sẽ hiện menu GRUB **5 giây** (mặc định **Ubuntu**, nhấn xuống chọn **Windows Boot Manager** để sang Windows 11).

---

## 4. Danh sách bộ script đi kèm (đồng bộ giữa Ubuntu, `luu file` & GitHub)
- `scripts/FIX_DOT1_WINPE.cmd` — Vá BCD & Registry `SYSTEM` ngay trong WinPE (cũng nằm sẵn ở gốc `luu file\` và `WIN11_SETUP\`).
- `scripts/FIX_SAU_KHI_CAI_WIN11.bat` — Tối ưu Windows 11 sau khi vào Desktop (cũng nằm sẵn ở gốc `luu file\`).
- `scripts/fix_grub_dualboot.sh` — Khôi phục menu GRUB mặc định Ubuntu + Windows 11 (symlink sẵn tại `/home/phuc/fix_grub_dualboot.sh`).
- `scripts/enable_nvme_installer_grub.sh` — Bật lại dòng cài Windows 11 từ NVMe `WIN11_SETUP` trong GRUB khi cần cài lại.
- `scripts/prepare_win11_dualboot.sh` & `scripts/setup_nvme_win11_installer.sh` — Script gốc tạo USB UEFI thuần (FAT32 + split WIM) và phân vùng cài `WIN11_SETUP` trên NVMe.
