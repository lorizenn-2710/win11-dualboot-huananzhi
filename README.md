# Win11 25H2 + Ubuntu 26.04 Dual-Boot Kit (HUANANZHI B760M-D4)

Bộ tài liệu SOP & script chuẩn hóa để cài đặt và phục hồi Dual-Boot **Windows 11 25H2 + Ubuntu 26.04** trên cấu hình:
- **Mainboard**: HUANANZHI B760M-D4 V2.0 (AMI BIOS `5.27`, microcode gốc `0x115`)
- **CPU**: Intel Core i5-14400F
- **GPU**: NVIDIA GeForce RTX 3060 12GB
- **SSD**: Crucial P3 Plus 1TB NVMe (`CT1000P3PSSD8`, GPT)

## Tài liệu chính
- Đọc đầy đủ quy trình 4 giai đoạn tại: **[SOP_CAI_WIN11_DUALBOOT_HUANANZHI.md](./SOP_CAI_WIN11_DUALBOOT_HUANANZHI.md)**

## Tóm tắt nhanh khi cần cài lại Windows 11
1. *(Nếu menu GRUB chưa có dòng cài NVMe)* Trong Ubuntu chạy:
   ```bash
   sudo bash /home/phuc/win11-dualboot-huananzhi/scripts/enable_nvme_installer_grub.sh
   ```
2. **Rút bảng vẽ VEIKK VK640 & USB thừa** → Restart → GRUB chọn `>>> CAI WINDOWS 11 25H2 (Tu SSD NVMe) <<<` → Format đúng **Partition 3 (`~233.6 GB`)** → Next.
3. Restart lần 1 → vào lại WinPE → `Shift + F10` chạy:
   ```cmd
   for %i in (C D E F G H) do @if exist %i:\FIX_DOT1_WINPE.cmd %i:\FIX_DOT1_WINPE.cmd
   ```
   rồi gõ `wpeutil reboot`.
4. Vào **BIOS (`Delete`)**: `CSM Support = Disabled`, `C states = Disabled`, `VT-d = Disabled`, `Boot #1 = Windows Boot Manager` → Save & Reset.
5. Vào Desktop Windows 11 → chạy **`luu file\FIX_SAU_KHI_CAI_WIN11.bat`** (Admin) → Windows Update + NVIDIA Driver → vào lại Ubuntu (`F11`) chạy:
   ```bash
   sudo bash /home/phuc/fix_grub_dualboot.sh
   ```
