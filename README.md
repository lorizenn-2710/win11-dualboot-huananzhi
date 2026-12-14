# Dual-Boot Windows 11 24H2/25H2 + Linux (Ubuntu) — Root-Cause Knowledge Base & Toolkit

> **Áp dụng thực chiến cho**: Các bo mạch chủ dùng AMI BIOS / mainboard LGA1700 nội địa (**HUANANZHI B760M-D4**, Machinist, Jginyue, Qiyida...), CPU **Intel Gen 12/13/14 (đặc biệt dòng F không iGPU như i5-14400F)**, **SSD NVMe DRAM-less (Crucial P3/P3 Plus, WD SN770...)** và GPU rời (**NVIDIA RTX 30/40 series**).

---

## Vì sao kho tài liệu này tồn tại?
Rất nhiều người cài song song **Windows 11 24H2 / 25H2 + Ubuntu** gặp những lỗi "oái oăm" không có trong hướng dẫn thông thường:
- Cài xong pha 1 nhưng **tắt hẳn nguồn rồi bật lại**, **treo cứng đúng 1 chấm trắng** dưới logo main hoặc **boot loop vô tận** (dù Ubuntu và WinPE vẫn chạy cực mượt!).
- Báo lỗi giả **"Install driver to show hardware"** khi cài bằng USB/Ventoy (dù không hề thiếu driver SSD!).
- Cài bằng Anhdv Boot / WinNTSetup xong nhưng boot lên **thiếu `winload.efi` / lỗi `0xc000000e` / `Windows Rollback`**.
- Trong BIOS HUANANZHI chỉnh **`Re-Size BAR` & `Above 4G Decoding` = Disabled** nhưng lưu xong vẫn tự nhảy về `Enabled`.
- Cài xong mất menu Ubuntu, hoặc sang Ubuntu bị khóa phân vùng NTFS dùng chung / lệch giờ 7 tiếng.

Kho này tổng hợp **đầy đủ nguyên nhân gốc rễ (đã đo kiểm trực tiếp từ kernel log, UEFI NVRAM, Registry `SYSTEM` và `BCD`)** kèm **bộ script xử lý tự động** để bạn tự chẩn đoán và cài thành công trong **1 lần duy nhất**.

---

## Sơ đồ chẩn đoán nhanh lỗi cài Windows 11 Dual-Boot

```mermaid
flowchart TD
    A["Bắt đầu cài Win 11 24H2/25H2 + Linux"] --> B{"Lỗi ở bước nào?"}
    B -->|"Không thấy ổ / Đòi driver"| C["Case 2: Kiểm tra Intel VMD=Disabled + Bỏ Ventoy/USB chậm -> Cài từ NVMe FAT32"]
    B -->|"Không chọn được phân vùng"| D["Case 4: CSM=Disabled + Bấm 'Previous version of Setup' (KHÔNG chạy diskpart clean!)"]
    B -->|"Treo 1 chấm trắng / Tắt nguồn / Boot loop"| E["Case 1 & 7: Chạy FIX_DOT1_WINPE.cmd trong WinPE + Tắt VT-d & C-States trong BIOS"]
    B -->|"Thiếu winload.efi / 0xc000000e / Rollback"| F["Case 3: Dọn sạch BCD/EFI cũ trên ESP & phân vùng dữ liệu + xóa NVRAM trùng"]
    B -->|"Kẹt OOBE mất mạng / Ép TK Microsoft"| G["Case 10: Shift+F10 -> start ms-cxh:localonly hoặc oobe\\bypassnro"]
    B -->|"Cài xong mất menu Ubuntu / Khóa ổ NTFS"| H["Case 11: Chạy FIX_SAU_KHI_CAI_WIN11.bat + F11 vào Ubuntu chạy fix_grub_dualboot.sh"]
```

---

## 1. Tài liệu trong kho
- **[CAI_WIN11_TU_SSD_KHONG_CAN_USB.md](./CAI_WIN11_TU_SSD_KHONG_CAN_USB.md)** *(Nổi bật)* — **Hướng dẫn cài Windows 11 trực tiếp từ phân vùng SSD/NVMe (không cần USB, không Ventoy)** áp dụng cho mọi máy Linux UEFI + GPT (`wimlib-imagex split` + FAT32 `0700` + GRUB `chainloader`).
- **[TROUBLESHOOTING_KNOWLEDGE_BASE.md](./TROUBLESHOOTING_KNOWLEDGE_BASE.md)** — **Bách khoa 12 nhóm lỗi thực tế** (triệu chứng → cơ chế kỹ thuật → lệnh pháp y kiểm chứng → cách sửa dứt điểm).
- **[SOP_CAI_WIN11_DUALBOOT_HUANANZHI.md](./SOP_CAI_WIN11_DUALBOOT_HUANANZHI.md)** — **Quy trình thực hành chuẩn 4 giai đoạn** đã kiểm chứng thực tế 100% (từ cài không cần USB bằng NVMe, vá BCD/Registry trong WinPE, chỉnh BIOS AMI, đến hoàn thiện hậu kỳ GRUB Dual-Boot).

---

## 2. Bộ script đi kèm (`scripts/`)

| Script | Tính phổ quát | Tác dụng |
| :--- | :---: | :--- |
| [`FIX_DOT1_WINPE.cmd`](./scripts/FIX_DOT1_WINPE.cmd) | **Dùng chung mọi máy** | Chạy trong WinPE (`Shift + F10`): tự tìm ổ Windows + gắn EFI, tắt `hypervisorlaunchtype`, `x2apicpolicy`, VBS/HVCI, HMB=0, `AutoReboot=0`, bật `sos` + `bootlog` |
| [`FIX_SAU_KHI_CAI_WIN11.bat`](./scripts/FIX_SAU_KHI_CAI_WIN11.bat) | **Dùng chung mọi máy** | Chạy trên Desktop Windows 11 (Admin): tắt Fast Startup (`powercfg /h off`), đồng bộ giờ UTC với Linux, đặt `HmbAllocationPolicy = 2` cho SSD NVMe DRAM-less, tắt chữ debug `sos` |
| [`fix_grub_dualboot.sh`](./scripts/fix_grub_dualboot.sh) | **Dùng chung mọi máy** | Chạy trên Ubuntu/Debian: đưa Ubuntu lên `#1` UEFI `BootOrder`, bật `os-prober`, hiện menu GRUB 5 giây (mặc định Ubuntu, chọn `Windows Boot Manager` để vào Windows 11) |
| [`enable_nvme_installer_grub.sh`](./scripts/enable_nvme_installer_grub.sh) | **Dùng chung mọi máy** | Tự tìm phân vùng FAT32 nhãn `WIN11_SETUP` và thêm lại dòng boot cài Windows 11 trực tiếp từ SSD vào GRUB |
| [`prepare_win11_dualboot.sh`](./scripts/prepare_win11_dualboot.sh) | *Tham khảo (chỉnh UUID/ISO)* | Xuất báo cáo SMBIOS/SMART, dọn rác EFI/NVRAM, tạo USB cài Windows 11 chuẩn UEFI FAT32 + tách `install.wim` bằng `wimlib-imagex` (không dùng Ventoy) |
| [`setup_nvme_win11_installer.sh`](./scripts/setup_nvme_win11_installer.sh) | *Tham khảo (chỉnh sector/ISO)* | Tạo phân vùng `WIN11_SETUP` (9.5 GB FAT32) trên SSD NVMe để cài Windows 11 không cần USB |

> **Lưu ý an toàn cho người đọc trên máy khác**: 4 script đầu tiên tự dò phân vùng/UUID động nên chạy được trực tiếp. Riêng 2 script tham khảo cuối (`prepare_win11_dualboot.sh` và `setup_nvme_win11_installer.sh`) có gắn sẵn thông số đĩa/UUID của máy mẫu (`HUANANZHI B760M-D4 + Crucial P3 Plus 1TB`) — **hãy đọc kỹ và sửa `ISO_PATH`, `TARGET_DISK`, `TARGET_PART_UUID`, sector trước khi chạy trên máy khác!**

---

## 3. Lưu ý đọc menu GRUB cho người mới dùng Dual-Boot
Trên màn hình đen **GNU GRUB** lúc bật máy:
- **`*Ubuntu`**: Mặc định tự vào sau 5 giây nếu không bấm phím nào.
- **`Windows Boot Manager (on /dev/nvme0n1p1)`**: **Đây chính là dòng để vào Windows 11** (GRUB luôn gọi Windows UEFI bằng tên `Windows Boot Manager`, không ghi chữ `Windows 11`). Dùng phím mũi tên xuống chọn dòng này rồi nhấn **Enter**.
- **`UEFI Firmware Settings`**: Chọn dòng này để vào thẳng BIOS mà không cần canh bấm phím `Delete` / `F2`.
