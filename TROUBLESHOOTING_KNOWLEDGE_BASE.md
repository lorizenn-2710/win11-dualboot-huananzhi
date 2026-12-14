# Bách Khoa Chẩn Đoán & Khắc Phục Lỗi Dual-Boot Windows 11 24H2/25H2 + Linux (HUANANZHI B760M-D4 / LGA1700 / NVMe)

Tài liệu tổng hợp **12 nhóm lỗi thực tế** ở đủ mọi tầng (BIOS/UEFI, Microcode, ACPI/DMAR, USB/Ventoy, NVMe HMB, EFI/BCD, Kernel Windows 11 24H2/25H2, Ngoại vi, OOBE và GRUB Dual-Boot) — nêu rõ **triệu chứng → cơ chế gốc → lệnh chẩn đoán trực tiếp → cách xử lý dứt điểm** cho từng trường hợp.

---

## Mục lục nhanh theo triệu chứng

| # | Triệu chứng bạn gặp | Nhảy tới mục |
| :---: | :--- | :--- |
| 1 | Cài xong pha 1 → **tắt hẳn nguồn (cold reboot)**, **treo cứng 1 chấm trắng**, hoặc **boot loop vô tận** | [Case 1](#case-1--treo-cứng-1-chấm-trắng-dot-1-freeze--tắt-hẳn-nguồn--boot-loop-ngay-sau-pha-1) |
| 2 | Màn hình cài Win báo **"Install driver to show hardware"** / **"A media driver your computer needs is missing"** | [Case 2](#case-2--lỗi-install-driver-to-show-hardware--a-media-driver-your-computer-needs-is-missing) |
| 3 | Cài bằng USB / Anhdv Boot / WinNTSetup xong nhưng boot lên **thiếu `winload.efi`, mã `0xc000000e` / `0xc0000225`, hoặc tự `Windows Rollback`** | [Case 3](#case-3--cài-xong-nhưng-lỗi-load--thiếu-file--mã-0xc000000e--0xc0000225--windows-rollback) |
| 4 | Không chọn được ổ cài: **"There was an error selecting this partition"**, **"We couldn't create a new partition"**, hoặc **sai chuẩn GPT/MBR** | [Case 4](#case-4--lỗi-chọn-phân-vùng-khi-cài-windows-11-24h225h2-trên-ổ-dual-boot) |
| 5 | Trong BIOS chỉnh **`Re-Size BAR` / `Above 4G Decoding` sang Disabled nhưng lưu xong vẫn tự nhảy về Enabled** | [Case 5](#case-5--bios-huananzhi-không-lưu-được-re-size-bar--above-4g-decoding-tự-nhảy-lại-enabled) |
| 6 | Lỗi **`Secure Boot Violation`**, **`AMI Test PK` (`PKfail`)**, thiếu khóa `UEFI CA 2023`, hoặc Linux báo **`SBAT Security Policy Violation`** | [Case 6](#case-6--secure-boot-violation-ami-test-pk-khóa-uefi-ca-2023--lỗi-sbat) |
| 7 | **Ubuntu chạy cực mượt nhưng Windows 11 lại treo/crash** (lệch microcode `0x115` vs `0x133` trên Intel Gen 13/14) | [Case 7](#case-7--ubuntu-chạy-mượt-nhưng-windows-11-treocrash-lệch-microcode-cpu-intel-gen-1314) |
| 8 | SSD NVMe DRAM-less (**Crucial P3 Plus** / Micron 2550 / Phison) bị **BSOD `CRITICAL_PROCESS_DIED`**, treo hoặc rớt ổ trên Win 11 24H2/25H2 | [Case 8](#case-8--ssd-nvme-dram-less-crucial-p3-plus-bsod-hoặc-rớt-ổ-do-hmb-trên-win-11-24h225h2) |
| 9 | **Màn hình đen** sau khi cài, lệch thứ tự `Disk 0`, hoặc treo PnP do ngoại vi USB (**VEIKK VK640**, hub, CPU dòng `F`) | [Case 9](#case-9--màn-hình-đen-treo-pnp-do-ngoại-vi-usb-veikk-vk640--gpu-rtx-3060--cpu-dòng-f) |
| 10 | Kẹt OOBE (**"Oops, you've lost internet connection"** / ép tài khoản Microsoft) hoặc **hiện 2 dòng `Windows 11 On volume 3`** | [Case 10](#case-10--kẹt-oobe-mất-mạng-ép-tài-khoản-microsoft--trùng-2-dòng-windows-11-lúc-boot) |
| 11 | Cài xong Win **mất menu chọn Ubuntu**, **Ubuntu không mở/ghi được ổ NTFS `luu file`**, hoặc **lệch giờ 7 tiếng** | [Case 11](#case-11--lỗi-hậu-kỳ-dual-boot-mất-grub-khóa-ổ-ntfs-luu-file-lệch-giờ-7-tiếng) |
| 12 | **Bộ lệnh pháp y từ Ubuntu** để tự bắt bệnh mọi lỗi cài Windows trong 60 giây | [Case 12](#case-12--bộ-lệnh-pháp-y-nhanh-chạy-từ-ubuntu-khi-windows-không-boot-được) |

---

## Case 1 — Treo cứng 1 chấm trắng (Dot-1 Freeze) / Tắt hẳn nguồn / Boot Loop ngay sau pha 1

### Triệu chứng
- Pha 1 cài đặt Windows 11 24H2/25H2 (giải nén & chép file trong WinPE) chạy xong 100% không báo lỗi.
- Khi cần restart, máy **tắt hẳn nguồn (cold power-off) rồi mới bật lại**.
- Sau đó máy tự khởi động lặp vô tận (boot loop) hoặc dừng chết ở logo mainboard kèm đúng **1 chấm trắng không xoay**.
- Kiểm tra trên ổ Windows thấy `Windows\System32\winevt\Logs` **rỗng 0 file** và `Windows\inf\setupapi.dev.log` **chưa từng được tạo**.

### Cơ chế gốc (Tại sao WinPE và Ubuntu chạy được còn Windows 11 25H2 lại chết?)
1. **Windows 11 24H2/25H2 ép bật VBS/HVCI mặc định** ngay trong Registry `ControlSet001\Control\DeviceGuard`:
   - `EnableVirtualizationBasedSecurity = 1`
   - `HypervisorEnforcedCodeIntegrity\Enabled = 1`
   - `RequireMicrosoftSignedBootChain = 1`
   - `CrashControl\AutoReboot = 1` (ẩn màn hình xanh bằng cách tự reset ngay lập tức).
2. **Xung đột Hypervisor (`hvloader.efi`) + bảng ACPI `DMAR` (VT-d / x2APIC) + Microcode cũ + `C-States`**:
   - WinPE (`boot.wim`) **không nạp Hypervisor/VBS và không bật VT-d DMA Remapping** nên chạy bình thường.
   - Khi Windows 11 thật khởi động, `winload.efi` gọi `hvloader.efi` kích hoạt VT-d/x2APIC trên bảng `DMAR` EDK2 (không có `RMRR`) kết hợp `CPU C-States` và microcode BIOS gốc `0x115` → **triple-fault ngay trước khi nhân `ntoskrnl.exe` kịp mount ổ `C:` để ghi log**.

### Cách chẩn đoán xác minh
Từ Ubuntu, mount read-only phân vùng Windows và xuất khóa `DeviceGuard` + `CrashControl`:
```bash
udisksctl mount -b /dev/nvme0n1p3 -o ro
reged -x /run/media/phuc/*/Windows/System32/config/SYSTEM '\\' 'ControlSet001\Control\DeviceGuard' /tmp/dg.reg && cat /tmp/dg.reg
```

### Cách xử lý dứt điểm
1. Vào **WinPE** → `Shift + F10` → chạy **`FIX_DOT1_WINPE.cmd`** (hoặc chạy tay):
   - Tắt trong **BCD**: `hypervisorlaunchtype off`, `x2apicpolicy disable`, `recoveryenabled no`, `bootstatuspolicy ignoreallfailures`, bật `sos on` + `bootlog yes`.
   - Tắt trong **Registry `SYSTEM`**: `EnableVirtualizationBasedSecurity = 0`, `RequireMicrosoftSignedBootChain = 0`, `HyperVVirtualizationBasedSecurityOptout = 1`, `HypervisorEnforcedCodeIntegrity\Enabled = 0`, `AutoReboot = 0`, `HmbAllocationPolicy = 0`.
2. Trong **BIOS**:
   - `Advanced → CPU Advanced Power Management → C states = Disabled` (giữ `Microcode 104 = Disabled`).
   - `Chipset → System Agent (SA) Configuration → VT-d = Disabled`.
3. *Lưu ý debug*: Nhờ `sos on` + `bootlog yes` + `AutoReboot = 0`, nếu còn bất kỳ lỗi nào khác, Windows sẽ **dừng ở đúng mã BSOD** hoặc ghi tên file `.sys` bị kẹt vào `C:\Windows\ntbtlog.txt` để xử lý chính xác.

---

## Case 2 — Lỗi `"Install driver to show hardware"` / `"A media driver your computer needs is missing"`

### 3 nguyên nhân hoàn toàn khác nhau (90% người dùng đoán nhầm sang thiếu driver SSD!)

#### Trường hợp 2A — USB lỗi / Ventoy / rút USB sớm khi cache chưa xả hết *(Phổ biến nhất!)*
- **Cơ chế**:
  - Trên máy RAM lớn (32 GB), Linux giữ tới **2–4 GB dữ liệu trong RAM page cache (`Dirty`)**. Nếu USB 2.0 giá rẻ (như chip `ITE UDisk` tốc độ ghi thật chỉ `~8–10 MB/s`) bị rút sớm hoặc không `sync`/`umount`, bảng GPT/exFAT sẽ hỏng (`Alternate GPT is invalid`, `Backup header: ERROR`, `exFAT: Some data may be corrupt`).
  - Ngoài ra, **Ventoy + Windows 11 24H2/25H2** (`install.wim` > 7 GB) rất hay bị WinPE mất đường dẫn đọc ISO sau khi khởi động → hiện màn hình đánh lừa *"Install driver to show hardware"*.
- **Cách kiểm tra**:
  - `journalctl -k | grep -iE "sda|gpt|exfat"`
  - `grep -E "Dirty|Writeback" /proc/meminfo` (phải về gần `0 kB` mới được rút USB!).
- **Cách xử lý**:
  - Bỏ Ventoy: tạo USB **MBR + FAT32 thuần chuẩn Microsoft** (`prepare_win11_dualboot.sh`), tách `install.wim` bằng `wimlib-imagex split ... 3800`, cắm cổng **USB 3.0 xanh phía sau main**.
  - **Tốt nhất**: Cài thẳng từ phân vùng FAT32 `WIN11_SETUP` (9.5 GB, type `0700`) nằm ngay trên SSD NVMe (`setup_nvme_win11_installer.sh`) → **bỏ hoàn toàn USB khỏi phương trình**.

#### Trường hợp 2B — Intel VMD / RAID đang bật trong BIOS
- **Cơ chế**: Khi Intel VMD bật, ổ NVMe bị ẩn sau PCI ID `8086:a77f` / `8086:467f` thay vì controller NVMe chuẩn (`class 0108`), khiến `stornvme.sys` gốc không thấy ổ.
- **Cách kiểm tra từ Linux**: `lspci -nn | grep -iE "NVMe|VMD|RAID|SATA"`. Nếu thấy trực tiếp `Non-Volatile memory controller [0108]` và `SATA AHCI [0106]` (không có `Volume Management Device`) thì VMD đã tắt.
- **Cách xử lý**: Vào BIOS đặt `Enable VMD controller = Disabled` & `SATA Mode = AHCI` (hoặc chép bộ driver Intel RST F6 `iaStorVD.sys` để Load Driver).

#### Trường hợp 2C — File ISO gốc tải về bị lỗi hỏng
- **Cách kiểm tra**: `wimlib-imagex split` hoặc `7z t <file.iso>` — nếu tách 100% không lỗi checksum là ISO sạch.

---

## Case 3 — Cài xong nhưng lỗi load / thiếu file / mã `0xc000000e` / `0xc0000225` / `Windows Rollback`

### Triệu chứng
- Dùng USB hoặc bộ cứu hộ (**Anhdv Boot / WinNTSetup**) bung Win xong xuôi, nhưng khởi động lại thì xoay vòng, báo thiếu `\Windows\system32\winload.efi`, mã `0xc000000e` / `0xc0000225`, hoặc kẹt ở `Windows Rollback`.

### Cơ chế gốc (Bẫy kinh điển khi cài đè nhiều lần!)
- Lần cài/sửa boot cũ để sót **nhiều bộ `EFI/Microsoft/Boot/BCD` nằm ở nhiều phân vùng khác nhau** (ví dụ 1 bộ trên `nvme0n1p1` ESP 100 MB còn sót `$WINDOWS.~BT\Sources\SafeOS` + `Windows Rollback`, và 1 bộ thứ hai bị ghi nhầm lên phân vùng dữ liệu NTFS `luu file` kèm 2 mục `Windows Boot Manager` trùng tên `Boot0007` & `Boot0008` trong NVRAM BIOS).
- Khi restart sang pha 2, BIOS boot nhầm sang BCD cũ/sai phân vùng → chết load ngay lập tức.

### Cách chẩn đoán & xử lý triệt để
1. Kiểm tra NVRAM: `efibootmgr -v` → tìm và xóa sạch mọi mục `Windows Boot Manager` thừa/sai phân vùng (`sudo efibootmgr -b XXXX -B`).
2. Kiểm tra `/boot/efi/EFI/Microsoft` và tìm thư mục `EFI/` / `Recovery/` lạc trên phân vùng NTFS dữ liệu → backup rồi dọn sạch trước khi cài mới để ESP (`nvme0n1p1`) sạch bóng (trống ~90/96 MB) và **chỉ tồn tại duy nhất 1 bộ BCD** sau khi cài.

---

## Case 4 — Lỗi chọn phân vùng khi cài Windows 11 24H2/25H2 trên ổ Dual-Boot

### 3 biến thể lỗi & cách xử lý tương ứng
1. **`"Windows cannot be installed to this disk. The selected disk is of the GPT partition style"`**:
   - *Nguyên nhân*: Đang boot bộ cài ở chế độ Legacy/CSM trên ổ GPT.
   - *Sửa*: Vào BIOS đặt **`CSM Support = Disabled`** và ở Boot Menu (`F11`/`F7`) bắt buộc chọn dòng có chữ **`UEFI:`** (hoặc cài từ GRUB UEFI).
2. **Không thấy vùng trống để cài / báo không cài được lên phân vùng hiện có**:
   - *Nguyên nhân*: Phân vùng đích đang định dạng `ext4` (Linux) hoặc còn rác chữ ký filesystem.
   - *Sửa*: Từ Linux chạy `wipefs -a` + `sgdisk -d <slot>` để tạo `Unallocated Space` sạch, hoặc trong màn hình chọn ổ Windows bấm **Format** đúng phân vùng Windows (`~233.6 GB`).
3. **`"There was an error selecting this partition for install"` / `"We couldn't create a new partition"`** trên bộ cài mới `MOUPG` 24H2/25H2:
   - *Nguyên nhân*: Bộ cài mới của 24H2/25H2 hay kén ổ chia nhiều phân vùng Linux + Windows + WinRE.
   - *Sửa*: Quay lại màn hình *"Select setup option"* → bấm dòng chữ nhỏ **`Previous version of Setup`** ở góc dưới để dùng bộ cài cổ điển ổn định hơn nhiều.
   - **CẢNH BÁO ĐỎ**: **TUYỆT ĐỐI KHÔNG làm theo hướng dẫn mạng gõ `diskpart → clean`** trên ổ đang Dual-Boot — lệnh `clean` sẽ xóa sạch bảng phân vùng làm mất toàn bộ Ubuntu và ổ `luu file`!

---

## Case 5 — BIOS HUANANZHI không lưu được `Re-Size BAR` & `Above 4G Decoding` (tự nhảy lại Enabled)

### Triệu chứng
- Vào `Chipset → System Agent (SA) Configuration` đổi `Re-Size BAR Support` và `Above 4G Decoding` sang `Disabled`, lưu bằng `F10` lẫn `Save Changes and Reset`, vào lại BIOS vẫn thấy cả 2 là `Enabled`.

### Cơ chế gốc
- Đọc trực tiếp từ `lspci -vv` & `journalctl -k`: khi chạy thuần UEFI (`CSM = Disabled`) trên `HUANANZHI B760M-D4` (`AMI 5.27`), không chỉ GPU RTX 3060 (`BAR 1: 16 GB @ 0x4000000000`) mà cả **USB xHCI (`00:14.0`), Intel ME (`00:16.0`), Audio (`00:1f.3`), SMBus (`00:1f.4`)** đều được BIOS ánh xạ vào vùng địa chỉ 64-bit trên 4 GB (`0x4402xxxxxx`).
- Ngoài ra, AMI BIOS trên HUANANZHI thường xung đột khi tắt đồng thời cả 2 mục trong cùng 1 lần lưu (hoặc bị tab `Advanced → PCI Subsystem Settings` ghi đè).

### Kết luận & xử lý
- **Không phải lỗi hết pin CMOS** (nếu pin CMOS chết thì ngày giờ RTC sẽ tụt về năm 2024/2000).
- **KHÔNG cần tắt `Above 4G` hay `Re-Size BAR`** — giữ nguyên `Enabled`, tập trung sửa đúng nguyên nhân gốc ở Case 1 (`VBS/HVCI`, `VT-d`, `C states`).

---

## Case 6 — `Secure Boot Violation`, `AMI Test PK`, khóa `UEFI CA 2023` & lỗi `SBAT`

### Các bẫy thực tế trên main nội địa + Dual-Boot Linux
1. **`DO NOT TRUST - AMI Test PK` (`PKfail`)**:
   - Main HUANANZHI xuất xưởng với khóa test mặc định của AMI trong biến `PK`, nhưng biến `db`/`KEK` trong NVRAM máy bạn đã được cập nhật sẵn cả khóa **2011** và **2023** (`Microsoft UEFI CA 2023`, `Microsoft Corporation KEK 2K CA 2023`).
   - **TUYỆT ĐỐI KHÔNG bấm `Restore Factory Keys` / `Reset to Setup Mode` / `Delete All Secure Boot Variables`** trong BIOS → sẽ xóa mất khóa 2023 khỏi NVRAM!
2. **`Secure Boot` khi cài Dual-Boot**:
   - Giữ **`Secure Boot = Disabled`** trong suốt quá trình cài (tránh kẹt chữ ký bootloader 2023/2011 và tránh chặn GRUB/shim). Chỉ bật lại sau khi cả Windows và Ubuntu đã cập nhật đầy đủ nếu cần chơi game anti-cheat (Valorant/Faceit).
3. **Lỗi `"Verifying shim SBAT data failed: Security Policy Violation"`** khi vào Ubuntu sau đợt Windows Update:
   - *Nguyên nhân*: Windows Update đẩy chính sách SBAT mới vào UEFI chặn bản `shim` Linux cũ.
   - *Sửa*: Tắt tạm Secure Boot trong BIOS → vào Ubuntu chạy `sudo apt update && sudo apt upgrade` để cập nhật `shim-signed` và `grub-efi-amd64-signed` lên bản mới nhất → bật lại Secure Boot nếu cần.

---

## Case 7 — Ubuntu chạy mượt nhưng Windows 11 treo/crash (Lệch Microcode CPU Intel Gen 13/14)

### Cơ chế gốc
- Đo trực tiếp trên máy: BIOS `HUANANZHI B760M-D4` (`03/06/2024`) chỉ có microcode gốc **`0x115`** (đời đầu 2023, trước loạt bản vá điện áp/Vmin Shift `0x125`/`0x129`/`0x12B`/`0x12F`/`0x133` của Intel cho Gen 13/14).
- **Ubuntu** nạp gói `intel-ucode` nâng CPU từ **`0x115` → `0x133`** ngay ở pha initrd trước khi nhân chạy.
- **Windows 11 ISO gốc** mang `mcupdate_GenuineIntel.dll` đời cũ (`Apr 1 2024`), nên CPU vẫn chạy microcode cũ trong pha khởi động đầu tiên.

### Cách xử lý an toàn
1. Trong BIOS: tắt **`C states = Disabled`**, giữ **`Microcode 104 = Disabled`** (tuyệt đối không bật `0x104` vì còn cũ hơn nữa!), giữ RAM ở mức mặc định **`2667 MT/s (1.2V)`** (tắt XMP lúc cài).
2. Ngay sau khi vào được Windows 11: chạy **Windows Update** đầy đủ để Windows tự cập nhật `mcupdate_GenuineIntel.dll` mới nhất.
3. Chỉ cân nhắc flash BIOS mới nếu nhận trực tiếp đúng file ROM từ hãng HUANANZHI cho chính xác mã **`B760M-D4 V2.0`** (flash nhầm bản D5/Plus sẽ brick main).

---

## Case 8 — SSD NVMe DRAM-less (`Crucial P3 Plus`) BSOD hoặc rớt ổ do HMB trên Win 11 24H2/25H2

### Cơ chế gốc
- `Crucial P3 Plus` (`CT1000P3PSSD8`, Micron 2550 / DRAM-less) dùng **64 MB RAM hệ thống làm HMB (Host Memory Buffer)**.
- Windows 11 24H2/25H2 thay đổi cơ chế cấp phát HMB của `stornvme.sys`, dễ gây timeout PCIe → BSOD `CRITICAL_PROCESS_DIED` / `UNEXPECTED_STORE_EXCEPTION` hoặc treo máy khi ghi nặng/tỉnh dậy sau ngủ.

### Cách xử lý
- Trong lúc boot lần đầu (`FIX_DOT1_WINPE.cmd`): đặt `HKLM\SYSTEM\ControlSet001\Control\StorPort\HmbAllocationPolicy = 0` (tắt hẳn HMB để chắc chắn vượt qua OOBE).
- Sau khi vào Desktop (`FIX_SAU_KHI_CAI_WIN11.bat`): đặt `HmbAllocationPolicy = 2` (giới hạn an toàn) và cài **Crucial Storage Executive** để kiểm tra bản firmware mới hơn `P9CR413`.

---

## Case 9 — Màn hình đen, treo PnP do ngoại vi USB (`VEIKK VK640`) & GPU RTX 3060 / CPU dòng `F`

- **Bảng vẽ USB (`VEIKK VK640`) / Hub USB / Ổ gắn ngoài**: Có thể gây treo pha quét thiết bị (PnP) lúc boot lần đầu hoặc làm lệch thứ tự `Disk 0` khi chạy `diskpart` trong WinPE → **luôn rút hết, chỉ giữ bàn phím + chuột + dây mạng** cho tới khi vào Desktop Windows.
- **CPU `i5-14400F` không có iGPU**: Dây HDMI/DisplayPort **bắt buộc cắm trực tiếp vào RTX 3060** (cắm vào mainboard sẽ đen màn hình hoàn toàn).
- **Màn hình đen sau khi restart vào Windows lần đầu**: Chờ 3–5 phút để Windows tự nạp driver RTX 3060; nếu vẫn đen có con trỏ chuột, bấm **`Win + Ctrl + Shift + B`** để khởi động lại driver đồ họa.

---

## Case 10 — Kẹt OOBE mất mạng, ép tài khoản Microsoft & trùng 2 dòng `Windows 11` lúc boot

- **OOBE báo `"Oops, you've lost internet connection"` hoặc muốn tạo tài khoản Local**:
  - Bấm **`Shift + F10`** mở CMD → gõ `start ms-cxh:localonly` (hoặc rút dây mạng rồi gõ `oobe\bypassnro`) → nhấn **Enter**.
- **Màn hình xanh hiện 2 dòng `"Windows 11 On volume 3"`** (do cài đè lên phân vùng cũ):
  - Chọn **dòng trên cùng** để vào Windows mới.
  - Vào được Desktop bấm **`Win + R`** → gõ `msconfig` → tab **Boot** → xóa dòng `Windows 11` thừa (dòng **không** có chữ `Current OS`).

---

## Case 11 — Lỗi hậu kỳ Dual-Boot: Mất GRUB, khóa ổ NTFS `luu file`, lệch giờ 7 tiếng

1. **Mất menu chọn Ubuntu sau khi cài hoặc cập nhật Windows**:
   - *Nguyên nhân*: Windows tự đẩy `Windows Boot Manager` lên `#1` trong UEFI `BootOrder` (Ubuntu còn nguyên 100%).
   - *Sửa*: Khởi động lại → bấm **`F11`** (hoặc `F7`) → chọn **`Ubuntu`** → chạy `sudo bash /home/phuc/fix_grub_dualboot.sh`.
2. **Ubuntu không mở hoặc chỉ đọc được ổ NTFS `luu file` (hoặc lỗi corrupt file)**:
   - *Nguyên nhân*: Windows bật **Fast Startup** lưu trạng thái ngủ đông (`hiberfil.sys`) giữ khóa phân vùng NTFS.
   - *Sửa*: Trong Windows CMD Admin chạy `powercfg /h off` (đã gộp sẵn trong `FIX_SAU_KHI_CAI_WIN11.bat`).
3. **Đồng hồ Windows và Ubuntu lệch nhau đúng 7 tiếng**:
   - *Nguyên nhân*: Linux lưu giờ **UTC** vào BIOS RTC còn Windows lưu **Local Time (UTC+7)**.
   - *Sửa*: Trong Windows CMD Admin chạy `reg add "HKLM\SYSTEM\CurrentControlSet\Control\TimeZoneInformation" /v RealTimeIsUniversal /t REG_DWORD /d 1 /f` (đã gộp sẵn trong `FIX_SAU_KHI_CAI_WIN11.bat`).
4. **Vào màn hình đen GRUB nhưng không thấy dòng chữ `"Windows 11"`**:
   - *Giải thích*: Trên chuẩn UEFI, `os-prober` luôn đặt tên mục khởi động Windows là **`Windows Boot Manager (on /dev/nvme0n1p1)`** (thường nằm ngay dưới các dòng `Ubuntu` và `Memory test`). **Đó chính là Windows 11** — dùng phím mũi tên xuống chọn dòng đó rồi nhấn **Enter**.
   - *(Mẹo làm gọn menu GRUB)*: Nếu muốn ẩn 2 dòng `Memory test (mt86+x64)` cho gọn, chạy `sudo chmod -x /etc/grub.d/20_memtest86+ && sudo update-grub`.

---

## Case 12 — Bộ lệnh pháp y nhanh (chạy từ Ubuntu khi Windows không boot được)

```bash
# 1. Kiểm tra phân vùng, UEFI BootOrder, dung lượng /boot/efi
lsblk -o NAME,SIZE,FSTYPE,PTTYPE,LABEL,UUID,MOUNTPOINT -e 7
efibootmgr -v
df -h /boot/efi

# 2. Kiểm tra phần cứng, microcode BIOS, bảng DMAR/ACPI, lỗi USB/NVMe
journalctl -k -b --no-pager | grep -iE "microcode|DMAR|TPM|secureboot|nvme|sda|error"
sudo nvme smart-log /dev/nvme0
sudo dmidecode -t bios -t memory

# 3. Kiểm tra tốc độ xả bộ đệm khi ghi USB (phải về ~0 trước khi rút!)
grep -E "Dirty|Writeback" /proc/meminfo

# 4. Đọc log cài đặt & crash của Windows 11 mà không làm bẩn phân vùng NTFS
udisksctl mount -b /dev/nvme0n1p3 -o ro
WIN=$(lsblk -no MOUNTPOINT /dev/nvme0n1p3)
tail -n 50 "$WIN/Windows/Panther/setupact.log"
cat "$WIN/Windows/Panther/setuperr.log"
cat "$WIN/Windows/ntbtlog.txt" 2>/dev/null | tail -n 60
ls -la "$WIN/Windows/Minidump" "$WIN/Windows/System32/winevt/Logs"

# 5. Đọc cấu hình VBS/CrashControl trong Registry SYSTEM và chuỗi trong BCD
reged -x "$WIN/Windows/System32/config/SYSTEM" '\\' 'ControlSet001\Control\DeviceGuard' /tmp/dg.reg && cat /tmp/dg.reg
strings -el /boot/efi/EFI/Microsoft/Boot/BCD | grep -iE "winload|windows|safeos|rollback|efi"

# 6. Unmount sạch sau khi kiểm tra
udisksctl unmount -b /dev/nvme0n1p3
```
