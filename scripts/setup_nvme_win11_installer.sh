#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Astrix — Internal NVMe Windows 11 25H2 Installer Builder (Zero-USB Method)
# Creates a 9.5 GiB FAT32 installer partition (nvme0n1p7) at the tail of the
# 244 GiB free gap, leaving 234.5 GiB Unallocated Space right in front of it,
# copies & splits Win11 25H2 ISO onto NVMe, and adds a 1-click GRUB + UEFI entry.
# ==============================================================================

ISO_PATH="/home/phuc/Bản tải về/Win11_25H2_English_x64_v2.iso"
DISK="/dev/nvme0n1"
PART="/dev/nvme0n1p7"
ISO_MNT="/mnt/win11_iso_nvme"
NVME_MNT="/mnt/win11_setup_nvme"
GRUB_CUSTOM="/etc/grub.d/42_win11_nvme_installer"

# Exact verified 1 MiB-aligned sectors at tail of the 244.02 GiB gap (p2 end=239615, p4 start=512002048)
P7_START=492079104
P7_END=512002047

cleanup() {
  set +e
  sync
  mountpoint -q "$NVME_MNT" && umount "$NVME_MNT"
  mountpoint -q "$ISO_MNT" && umount "$ISO_MNT"
  rmdir "$NVME_MNT" "$ISO_MNT" 2>/dev/null
}
trap cleanup EXIT

if [[ "${EUID}" -ne 0 ]]; then
  echo "[!] Hay chay script bang sudo/pkexec."
  exit 1
fi

if [[ ! -f "$ISO_PATH" ]]; then
  echo "[!] Khong tim thay ISO tai: $ISO_PATH"
  exit 1
fi

echo "=== [1/5] Xac minh khoang trong 244 GiB tren $DISK ==="
if [[ -b /dev/nvme0n1p3 ]]; then
  echo "[!] /dev/nvme0n1p3 van ton tai! Hay chay prepare_win11_dualboot.sh truoc."
  exit 1
fi

P2_START=$(cat /sys/block/nvme0n1/nvme0n1p2/start)
P2_SIZE=$(cat /sys/block/nvme0n1/nvme0n1p2/size)
P2_END=$((P2_START + P2_SIZE - 1))
P4_START=$(cat /sys/block/nvme0n1/nvme0n1p4/start)

if [[ "$P2_END" -ge "$P7_START" || "$P7_END" -ge "$P4_START" ]]; then
  echo "[!] LOI AN TOAN: Sector p7 ($P7_START..$P7_END) cham vao p2 ($P2_END) hoac p4 ($P4_START)!"
  exit 1
fi
echo "  [OK] Khoang trong xac minh: p2 ket thuc tai $P2_END, p4 bat dau tai $P4_START."
echo "       -> Unallocated cho Windows 11 C: = 234.52 GiB (sector $((P2_END+1))..$((P7_START-1)))"
echo "       -> Phan vung bo cai NVMe (p7)   =   9.50 GiB (sector $P7_START..$P7_END)"

echo "=== [2/5] Tao & format FAT32 phan vung bo cai $PART (9.5 GiB, type 0700) ==="
if [[ -b "$PART" ]]; then
  CURRENT_LABEL="$(blkid -s LABEL -o value "$PART" || true)"
  if [[ "$CURRENT_LABEL" == "WIN11_SETUP" ]]; then
    echo "  -> Tai su dung $PART (WIN11_SETUP)..."
    umount "$PART" 2>/dev/null || true
  else
    echo "[!] $PART da ton tai voi nhan '$CURRENT_LABEL'! Dung lai de an toan."
    exit 1
  fi
else
  sgdisk -n 7:${P7_START}:${P7_END} -t 7:0700 -c 7:"WIN11_SETUP" "$DISK"
  partprobe "$DISK"
  udevadm settle
  sleep 2
fi

wipefs -a "$PART"
mkfs.vfat -F 32 -n WIN11_SETUP "$PART"
udevadm settle
P7_UUID="$(blkid -s UUID -o value "$PART")"
echo "  [OK] Da tao $PART (FAT32, LABEL=WIN11_SETUP, UUID=$P7_UUID)"

echo "=== [3/5] Chep bo cai Windows 11 25H2 & tach install.wim len SSD NVMe ==="
mkdir -p "$ISO_MNT" "$NVME_MNT"
mount -o loop,ro "$ISO_PATH" "$ISO_MNT"
mount -o umask=000 "$PART" "$NVME_MNT"

rsync -rltD --no-perms --no-owner --no-group --info=progress2 \
  --exclude='sources/install.wim' \
  "$ISO_MNT/" "$NVME_MNT/"

wimlib-imagex split "$ISO_MNT/sources/install.wim" "$NVME_MNT/sources/install.swm" 3800
sync

echo "  -> Xac minh file boot tren $PART:"
ls -lh "$NVME_MNT/efi/boot/bootx64.efi" \
       "$NVME_MNT/efi/microsoft/boot/bcd" \
       "$NVME_MNT/boot/boot.sdi" \
       "$NVME_MNT/sources/boot.wim" \
       "$NVME_MNT/sources"/install*.swm

umount "$NVME_MNT"
umount "$ISO_MNT"

echo "=== [4/5] Them muc 1-click vao GRUB Menu & bat menu chon 10 giay ==="
cat > "$GRUB_CUSTOM" <<EOF
#!/bin/sh
exec tail -n +3 \$0
menuentry ">>> CAI WINDOWS 11 25H2 (Tu SSD NVMe - Khong can USB) <<<" {
    insmod part_gpt
    insmod fat
    search --no-floppy --fs-uuid --set=root ${P7_UUID}
    chainloader /efi/boot/bootx64.efi
}
EOF
chmod +x "$GRUB_CUSTOM"

cp -a /etc/default/grub /etc/default/grub.bak.pre-nvme-setup
sed -i 's/^GRUB_TIMEOUT_STYLE=.*/GRUB_TIMEOUT_STYLE=menu/' /etc/default/grub
sed -i 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=10/' /etc/default/grub
if grep -q '^#\?GRUB_DISABLE_OS_PROBER=' /etc/default/grub; then
  sed -i 's/^#\?GRUB_DISABLE_OS_PROBER=.*/GRUB_DISABLE_OS_PROBER=false/' /etc/default/grub
else
  echo 'GRUB_DISABLE_OS_PROBER=false' >> /etc/default/grub
fi

update-grub

echo "=== [5/5] Them muc du phong trong UEFI Boot Menu (giu Ubuntu dung dau) ==="
# Xoa muc cu neu da tung tao
mapfile -t OLD_NVME_IDS < <(efibootmgr | awk '/Cai Windows 11 \(NVMe\)/ {sub(/^Boot/, "", $1); sub(/\*$/, "", $1); print $1}')
for bid in "${OLD_NVME_IDS[@]}"; do
  efibootmgr -b "$bid" -B >/dev/null || true
done

efibootmgr -c -d "$DISK" -p 7 -L "Cai Windows 11 (NVMe)" -l '\efi\boot\bootx64.efi' >/dev/null

# Dam bao Ubuntu luon o vi tri #1 trong BootOrder de vao GRUB menu
UBUNTU_ID="$(efibootmgr | awk '/Ubuntu/ {sub(/^Boot/, "", $1); sub(/\*$/, "", $1); print $1; exit}')"
if [[ -n "$UBUNTU_ID" ]]; then
  CURRENT_ORDER="$(efibootmgr | awk -F': ' '/^BootOrder:/ {print $2}')"
  NEW_ORDER="$UBUNTU_ID"
  IFS=',' read -ra PARTS <<< "$CURRENT_ORDER"
  for p in "${PARTS[@]}"; do
    if [[ "$p" != "$UBUNTU_ID" && -n "$p" ]]; then
      NEW_ORDER="${NEW_ORDER},${p}"
    fi
  done
  efibootmgr -o "$NEW_ORDER" >/dev/null
fi

echo ""
echo "======================================================================"
echo "[OK] DA SETUP XONG BO CAI WINDOWS 11 TRUC TIEP TREN SSD NVME!"
echo "Trang thai o cung:"
lsblk -o NAME,SIZE,FSTYPE,PTTYPE,LABEL,UUID,MOUNTPOINT -e 7
echo ""
echo "Trang thai UEFI Boot:"
efibootmgr
echo "======================================================================"
