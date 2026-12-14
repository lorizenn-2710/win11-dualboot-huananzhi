#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Astrix — Dual-Boot Windows 11 + Ubuntu 26.04 Preparation Script
# Target Hardware: HUANANZHI B760M-D4 (AMI 5.27), i5-14400F, Crucial P3 Plus 1TB
# Actions:
#   1. Export deep BIOS/SMBIOS/RAM/NVMe SMART hardware report
#   2. Unmount, wipe, and delete nvme0n1p3 (244 GiB /opt/resolve) -> Unallocated
#   3. Backup & clean stale EFI/NVRAM Windows Boot Manager conflicts
#   4. Rebuild USB drive as pure UEFI FAT32 + split install.wim (no Ventoy)
# ==============================================================================

AUTO_MODE="false"
if [[ "${1:-}" == "--auto" ]]; then
  AUTO_MODE="true"
fi

ISO_PATH="/home/phuc/Bản tải về/Win11_25H2_English_x64_v2.iso"
REPORT_PATH="/home/phuc/hardware_bios_report.txt"
EFI_BACKUP_DIR="/home/phuc/efi_backup_pre_win11"
LUU_FILE_MNT="/run/media/phuc/luu file"
TARGET_DISK="/dev/nvme0n1"
TARGET_PART="/dev/nvme0n1p3"
TARGET_PART_UUID="71ff20cb-e69f-46a4-81a9-c12a1c49dc07"

ISO_MNT="/mnt/win11_iso_tmp"
USB_MNT="/mnt/win11_usb_tmp"

cleanup() {
  set +e
  sync
  mountpoint -q "$USB_MNT" && umount "$USB_MNT"
  mountpoint -q "$ISO_MNT" && umount "$ISO_MNT"
  rmdir "$USB_MNT" "$ISO_MNT" 2>/dev/null
}
trap cleanup EXIT

if [[ "${EUID}" -ne 0 ]]; then
  echo "[!] Hay chay script bang sudo:"
  echo "    sudo bash $0"
  exit 1
fi

for cmd in dmidecode nvme smartctl lsblk blkid wipefs sgdisk parted partprobe mkfs.vfat efibootmgr rsync wimlib-imagex; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "[!] Thieu cong cu bat buoc: $cmd"
    exit 1
  fi
done

echo "======================================================================"
echo "  CHUAN BI DUAL-BOOT WINDOWS 11 + UBUNTU (HUANANZHI B760M-D4)"
echo "======================================================================"

# ------------------------------------------------------------------------------
# PHASE 0: Deep BIOS / SMBIOS / RAM / NVMe SMART Report
# ------------------------------------------------------------------------------
echo "[0/4] Dang xuat bao cao phan cung & BIOS chi tiet -> $REPORT_PATH ..."
{
  echo "=== GENERATED: $(date -Is) ==="
  echo ""
  echo "=== DMI BIOS / SYSTEM / BASEBOARD ==="
  dmidecode -t bios -t system -t baseboard
  echo ""
  echo "=== DMI PROCESSOR ==="
  dmidecode -t processor
  echo ""
  echo "=== DMI MEMORY (RAM SLOTS / SPEED / MANUFACTURER) ==="
  dmidecode -t memory
  echo ""
  echo "=== UEFI BOOT ENTRIES (BEFORE) ==="
  efibootmgr -v
  echo ""
  echo "=== NVME SMART LOG ($TARGET_DISK) ==="
  nvme smart-log /dev/nvme0 || true
  echo ""
  echo "=== SMARTCTL HEALTH ($TARGET_DISK) ==="
  smartctl -H -A "$TARGET_DISK" || true
  echo ""
  echo "=== BLOCK LAYOUT (BEFORE) ==="
  lsblk -o NAME,SIZE,FSTYPE,PTTYPE,PARTTYPENAME,LABEL,UUID,MOUNTPOINT -e 7
} > "$REPORT_PATH"
chown phuc:phuc "$REPORT_PATH" || true

echo "--- TOM TAT RAM & NVME SMART ---"
dmidecode -t memory | grep -E "Locator:|Size:|Type:|Speed:|Configured Memory Speed:|Manufacturer:|Part Number:" | grep -v "No Module" || true
nvme smart-log /dev/nvme0 | grep -E "critical_warning|temperature|available_spare|percentage_used|media_errors|num_err_log_entries" || true
echo "Da luu full bao cao tai: $REPORT_PATH"
echo ""

# ------------------------------------------------------------------------------
# PHASE 1: Free 244 GiB nvme0n1p3 (/opt/resolve) -> Unallocated Space
# ------------------------------------------------------------------------------
echo "[1/4] Kiem tra phan vung 244 GiB ($TARGET_PART)..."
if [[ -b "$TARGET_PART" ]]; then
  CURRENT_UUID="$(blkid -s UUID -o value "$TARGET_PART" || true)"
  if [[ "$CURRENT_UUID" != "$TARGET_PART_UUID" ]]; then
    echo "[!] CANH BAO: UUID cua $TARGET_PART la '$CURRENT_UUID', khong khop '$TARGET_PART_UUID'!"
    echo "    Dung lai de tranh xoa nham phan vung."
    exit 1
  fi

  echo "  -> Tim thay $TARGET_PART (244 GiB, UUID=$CURRENT_UUID, mount=/opt/resolve)."
  echo "  -> Phan vung nay se bi XOA HOAN TOAN thanh 244 GiB Unallocated Space cho Windows 11."
  echo "  -> CAC PHAN VUNG DUOC GIU NGUYEN 100%: p1 (/boot/efi), p2 (MSR), p4 (luu file), p5 (/), p6 (/home)."
  if [[ "$AUTO_MODE" != "true" ]]; then
    read -r -p "Nhap YES (viet hoa) de xac nhan xoa 244 GiB $TARGET_PART: " CONFIRM_P3
    if [[ "$CONFIRM_P3" != "YES" ]]; then
      echo "Da huy thao tac theo yeu cau."
      exit 0
    fi
  else
    echo "  -> Che do --auto: da xac nhan xoa 244 GiB $TARGET_PART."
  fi

  if mountpoint -q /opt/resolve; then
    echo "  -> Dang unmount /opt/resolve..."
    fuser -km /opt/resolve 2>/dev/null || true
    umount /opt/resolve
  fi

  echo "  -> Backup /etc/fstab -> /etc/fstab.bak.pre-win11 va vo hieu hoa dong /opt/resolve..."
  cp -a /etc/fstab /etc/fstab.bak.pre-win11
  sed -i "s|^UUID=${TARGET_PART_UUID}|# DISABLED_FOR_WIN11: UUID=${TARGET_PART_UUID}|" /etc/fstab

  echo "  -> Xoa chu ky ext4 tren $TARGET_PART..."
  wipefs -a "$TARGET_PART"

  echo "  -> Xoa slot phan vung 3 (khong doi so thu tu p4, p5, p6)..."
  sgdisk -d 3 "$TARGET_DISK"
  partprobe "$TARGET_DISK"
  sleep 2
  echo "  [OK] Da giai phong 244 GiB thanh Unallocated Space!"
else
  echo "  [INFO] $TARGET_PART da duoc xoa tu truoc (khong ton tai). Bo qua buoc xoa p3."
fi
echo ""

# ------------------------------------------------------------------------------
# PHASE 2: Clean Stale EFI & NVRAM Conflicts
# ------------------------------------------------------------------------------
echo "[2/4] Don rac EFI & NVRAM Windows cu (giu nguyen Ubuntu bootloader)..."
mkdir -p "$EFI_BACKUP_DIR"

if [[ -d /boot/efi/EFI/Microsoft ]]; then
  echo "  -> Backup /boot/efi/EFI/Microsoft -> $EFI_BACKUP_DIR/nvme0n1p1_Microsoft"
  rm -rf "$EFI_BACKUP_DIR/nvme0n1p1_Microsoft"
  cp -a /boot/efi/EFI/Microsoft "$EFI_BACKUP_DIR/nvme0n1p1_Microsoft"
  rm -rf /boot/efi/EFI/Microsoft
  echo "  [OK] Da don /boot/efi/EFI/Microsoft cu (trong them ~11 MB tren ESP)."
fi

if [[ -d "$LUU_FILE_MNT" ]]; then
  mkdir -p "$LUU_FILE_MNT/_old_win_efi_backup"
  for stray in EFI Recovery; do
    if [[ -d "$LUU_FILE_MNT/$stray" ]]; then
      echo "  -> Di chuyen thu muc sot '$LUU_FILE_MNT/$stray' -> '$LUU_FILE_MNT/_old_win_efi_backup/$stray'"
      rm -rf "$LUU_FILE_MNT/_old_win_efi_backup/$stray"
      mv "$LUU_FILE_MNT/$stray" "$LUU_FILE_MNT/_old_win_efi_backup/$stray"
    fi
  done
fi

chown -R phuc:phuc "$EFI_BACKUP_DIR" || true

# Xoa cac muc Windows Boot Manager trung/loi trong UEFI NVRAM
mapfile -t WIN_BOOT_IDS < <(efibootmgr | awk '/Windows Boot Manager/ {sub(/^Boot/, "", $1); sub(/\*$/, "", $1); print $1}')
if [[ "${#WIN_BOOT_IDS[@]}" -gt 0 ]]; then
  for bid in "${WIN_BOOT_IDS[@]}"; do
    echo "  -> Xoa muc NVRAM cu: Boot${bid} (Windows Boot Manager)"
    efibootmgr -b "$bid" -B >/dev/null
  done
else
  echo "  [INFO] Khong con muc Windows Boot Manager cu trong NVRAM."
fi

echo "  -> Trang thai EFI sau khi don:"
df -h /boot/efi
efibootmgr
echo ""

# ------------------------------------------------------------------------------
# PHASE 3: Rebuild USB as Pure UEFI FAT32 + Split install.wim (No Ventoy)
# ------------------------------------------------------------------------------
echo "[3/4] Chuan bi tao USB cai Windows 11 chuan UEFI thuan (FAT32 + split WIM)..."
if [[ ! -f "$ISO_PATH" ]]; then
  echo "[!] Khong tim thay file ISO tai: $ISO_PATH"
  exit 1
fi

mapfile -t USB_DISKS < <(lsblk -dpno NAME,TRAN,SIZE,MODEL | awk '$2=="usb" {print $0}')
if [[ "${#USB_DISKS[@]}" -eq 0 ]]; then
  echo "[!] Khong tim thay USB nao dang cam! Hay cam USB 32GB vao cong USB 3.0 (mau xanh) phia sau mainboard roi chay lai."
  exit 1
fi

echo "Cac o USB phat hien duoc:"
for i in "${!USB_DISKS[@]}"; do
  echo "  [$i] ${USB_DISKS[$i]}"
done

USB_DEV="$(echo "${USB_DISKS[0]}" | awk '{print $1}')"
if [[ "${#USB_DISKS[@]}" -gt 1 ]]; then
  read -r -p "Chon so thu tu USB muon format (mac dinh 0): " USB_IDX
  USB_IDX="${USB_IDX:-0}"
  USB_DEV="$(echo "${USB_DISKS[$USB_IDX]}" | awk '{print $1}')"
fi

if [[ "$USB_DEV" == *nvme* ]] || [[ "$(lsblk -dn -o TRAN "$USB_DEV")" != "usb" ]]; then
  echo "[!] LOI AN TOAN: $USB_DEV khong phai o USB! Dung lai ngay."
  exit 1
fi

echo ""
echo "  USB duoc chon: $USB_DEV ($(lsblk -dn -o SIZE,MODEL "$USB_DEV"))"
echo "  ISO nguon    : $ISO_PATH"
echo "  Toan bo du lieu tren $USB_DEV (Ventoy cu) se bi xoa va tao lai sach chuan UEFI FAT32."
if [[ "$AUTO_MODE" != "true" ]]; then
  read -r -p "Nhap YES (viet hoa) de bat dau ghi USB cai Windows 11 (hoac nhan Enter de bo qua): " CONFIRM_USB
else
  CONFIRM_USB="YES"
  echo "  -> Che do --auto: da xac nhan ghi lai USB $USB_DEV chuan UEFI FAT32."
fi

if [[ "$CONFIRM_USB" == "YES" ]]; then
  echo "  -> Unmount tat ca phan vung tren $USB_DEV..."
  for p in "${USB_DEV}"?*; do
    [[ -b "$p" ]] && umount "$p" 2>/dev/null || true
  done

  echo "  -> Xoa sach bang phan vung GPT/exFAT loi tren $USB_DEV..."
  sgdisk --zap-all "$USB_DEV"
  wipefs -a "$USB_DEV"

  echo "  -> Tao bang phan vung MBR + 1 phan vung FAT32 LBA (chuan Microsoft UEFI)..."
  parted -s "$USB_DEV" mklabel msdos
  parted -s "$USB_DEV" mkpart primary fat32 1MiB 100%
  parted -s "$USB_DEV" set 1 boot on
  partprobe "$USB_DEV"
  sleep 2

  USB_PART="${USB_DEV}1"
  mkfs.vfat -F 32 -n WIN11_UEFI "$USB_PART"

  mkdir -p "$ISO_MNT" "$USB_MNT"
  mount -o loop,ro "$ISO_PATH" "$ISO_MNT"
  mount -o umask=000 "$USB_PART" "$USB_MNT"

  echo "  -> Dang copy bo cai Windows 11 (tru install.wim >4GB)..."
  rsync -rltD --no-perms --no-owner --no-group --info=progress2 \
    --exclude='sources/install.wim' \
    "$ISO_MNT/" "$USB_MNT/"

  echo "  -> Dang tach sources/install.wim (7.06 GiB) thanh install.swm + install2.swm (3800 MB/file)..."
  echo "     (Buoc nay mat khoang 3-10 phut tuy toc do USB; KHONG rut USB!)"
  wimlib-imagex split "$ISO_MNT/sources/install.wim" "$USB_MNT/sources/install.swm" 3800

  echo "  -> Dang dong bo du lieu xuong chip nho USB (sync)..."
  sync

  echo "  -> Xac minh file quan trong tren USB:"
  ls -lh "$USB_MNT/efi/boot/bootx64.efi" "$USB_MNT/sources/boot.wim" "$USB_MNT/sources"/install*.swm

  umount "$USB_MNT"
  umount "$ISO_MNT"
  echo "  [OK] DA TAO XONG USB CAI WINDOWS 11 CHUAN UEFI THUAN!"
else
  echo "  [INFO] Da bo qua buoc tao lai USB."
fi

# ------------------------------------------------------------------------------
# PHASE 4: Final Verification
# ------------------------------------------------------------------------------
echo ""
echo "======================================================================"
echo "[4/4] HOAN TAT CHUAN BI! BANG PHAN VUNG HIEN TAI:"
lsblk -o NAME,SIZE,FSTYPE,PTTYPE,LABEL,MOUNTPOINT -e 7
echo ""
echo "BUOC TIEP THEO:"
echo "  1. Cam USB vao cong USB 3.0 (mau xanh) phia SAU mainboard."
echo "  2. Khoi dong lai may, bam DEL vao BIOS kiem tra theo file:"
echo "     /home/phuc/HUONG_DAN_CAI_WIN11_BIOS.md"
echo "  3. Bam F7 / F11 chon: UEFI: UDisk (KHONG chon Legacy)."
echo "  4. Khi chon o cai Win, chon dung: Drive 0 Unallocated Space (244.0 GB) -> Next."
echo "  5. Sau khi cai Win xong, vao lai Ubuntu va chay:"
echo "     sudo bash /home/phuc/fix_grub_dualboot.sh"
echo "======================================================================"
