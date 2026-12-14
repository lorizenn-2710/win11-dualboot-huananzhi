#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Astrix — Re-enable 1-Click NVMe Windows 11 Installer in GRUB Menu
# Uses existing FAT32 partition labeled WIN11_SETUP (UUID B296-4BCD)
# ==============================================================================

if [[ "${EUID}" -ne 0 ]]; then
  echo "[!] Hay chay script bang sudo:"
  echo "    sudo bash $0"
  exit 1
fi

SETUP_PART="$(blkid -L WIN11_SETUP || true)"
if [[ -z "$SETUP_PART" ]]; then
  echo "[!] Khong tim thay phan vung co nhan WIN11_SETUP!"
  exit 1
fi

SETUP_UUID="$(blkid -s UUID -o value "$SETUP_PART")"
GRUB_CUSTOM="/etc/grub.d/42_win11_nvme_installer"

cat > "$GRUB_CUSTOM" <<EOF
#!/bin/sh
exec tail -n +3 \$0
menuentry ">>> CAI WINDOWS 11 25H2 (Tu SSD NVMe - Khong can USB) <<<" {
    insmod part_gpt
    insmod fat
    search --no-floppy --fs-uuid --set=root ${SETUP_UUID}
    chainloader /efi/boot/bootx64.efi
}
EOF
chmod +x "$GRUB_CUSTOM"

sed -i 's/^GRUB_TIMEOUT_STYLE=.*/GRUB_TIMEOUT_STYLE=menu/' /etc/default/grub
sed -i 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=10/' /etc/default/grub
update-grub

echo "[OK] Da bat lai muc '>>> CAI WINDOWS 11 25H2 (Tu SSD NVMe - Khong can USB) <<<' (UUID=${SETUP_UUID}) trong GRUB!"
