# Win11 25H2 + Ubuntu 26.04 Dual-Boot — Knowledge Base & Toolkit (HUANANZHI B760M-D4)

Kho tài liệu nghiên cứu lỗi thực chiến + bộ script tự động hóa cho bài toán **Dual-Boot Windows 11 24H2/25H2 + Ubuntu** trên nền tảng **HUANANZHI B760M-D4 V2.0 (AMI BIOS 5.27) + Intel Core i5-14400F + RTX 3060 + Crucial P3 Plus NVMe**.

## 1. Tài liệu chính trong kho
1. **[TROUBLESHOOTING_KNOWLEDGE_BASE.md](./TROUBLESHOOTING_KNOWLEDGE_BASE.md)** *(Trọng tâm)* — **12 nhóm lỗi thực tế & phân tích cơ chế gốc**:
   - Treo cứng 1 chấm trắng (Dot-1 Freeze) / tắt nguồn / boot loop (VBS/HVCI + DMAR/VT-d/x2APIC + C-States + microcode `0x115`).
   - Lỗi `"Install driver to show hardware"` (phân biệt rõ USB/Ventoy/Dirty cache vs Intel VMD vs ISO lỗi).
   - Xung đột nhiều bộ `EFI/Microsoft/Boot/BCD` khi dùng Anhdv Boot / WinNTSetup (`0xc000000e`, `0xc0000225`, `Windows Rollback`).
   - Lỗi chọn phân vùng trên bộ cài mới `MOUPG` 24H2/25H2 & bẫy `diskpart clean`.
   - Tại sao BIOS HUANANZHI không lưu tắt `Re-Size BAR` & `Above 4G Decoding` (64-bit PCH BAR mapping).
   - Bẫy `AMI Test PK` (`PKfail`), khóa `UEFI CA 2023`, `Secure Boot Violation` & lỗi `SBAT` trên Linux.
   - Lệch microcode CPU Intel Gen 13/14 (`0x115` BIOS vs `0x133` Ubuntu).
   - Lỗi HMB trên SSD NVMe DRAM-less (`Crucial P3 Plus`).
   - Ngoại vi USB (`VEIKK VK640`), CPU dòng `F` không iGPU, kẹt OOBE, trùng 2 dòng boot Windows, mất GRUB, khóa ổ NTFS do Fast Startup, lệch giờ UTC.
   - Bộ lệnh pháp y nhanh chạy trực tiếp từ Ubuntu (`reged`, `strings -el BCD`, `Panther`, `journalctl -k`, `efibootmgr`).
2. **[SOP_CAI_WIN11_DUALBOOT_HUANANZHI.md](./SOP_CAI_WIN11_DUALBOOT_HUANANZHI.md)** — Quy trình thực hành 4 giai đoạn (checklist khi cần cài lại nhanh).

## 2. Bộ script sẵn dùng (`scripts/`)
| File | Tác dụng |
| :--- | :--- |
| `scripts/FIX_DOT1_WINPE.cmd` | Chạy trong WinPE (`Shift + F10`): tắt `hypervisorlaunchtype`, `x2apicpolicy`, VBS/HVCI, HMB=0, `AutoReboot=0`, bật `sos` + `bootlog` |
| `scripts/FIX_SAU_KHI_CAI_WIN11.bat` | Chạy trong Desktop Windows 11 (Admin): tắt Fast Startup, đồng bộ giờ UTC, đặt HMB=2 cho Crucial P3 Plus, tắt chữ debug `sos` |
| `scripts/fix_grub_dualboot.sh` | Chạy trên Ubuntu: đưa Ubuntu lên `#1` UEFI, bật `os-prober`, hiện menu GRUB 5 giây (mặc định Ubuntu + chọn Windows 11) |
| `scripts/enable_nvme_installer_grub.sh` | Chạy trên Ubuntu khi cần cài lại Win: bật lại dòng boot bộ cài `WIN11_SETUP` trực tiếp từ SSD NVMe trong GRUB |
| `scripts/prepare_win11_dualboot.sh` | Xuất báo cáo SMBIOS/SMART, dọn rác EFI/NVRAM, tạo USB cài Windows 11 chuẩn UEFI FAT32 + split `install.wim` (bỏ Ventoy) |
| `scripts/setup_nvme_win11_installer.sh` | Tạo phân vùng `WIN11_SETUP` (9.5 GB FAT32) ngay trên SSD NVMe + dòng boot 1-click trong GRUB & UEFI |
