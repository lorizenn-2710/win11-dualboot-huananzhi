#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Astrix — Post-Install GRUB Dual-Boot Repair (Ubuntu 26.04 + Windows 11)
# ==============================================================================

if [[ "${EUID}" -ne 0 ]]; then
  echo "[!] Hay chay script bang sudo:"
  echo "    sudo bash $0"
  exit 1
fi

echo "[1/3] Kiem tra & dua Ubuntu len dau UEFI BootOrder..."
efibootmgr -v

UBUNTU_ID="$(efibootmgr | awk '/Ubuntu/ {sub(/^Boot/, "", $1); sub(/\*$/, "", $1); print $1; exit}')"
WIN_ID="$(efibootmgr | awk '/Windows Boot Manager/ {sub(/^Boot/, "", $1); sub(/\*$/, "", $1); print $1; exit}')"

if [[ -n "$UBUNTU_ID" ]]; then
  CURRENT_ORDER="$(efibootmgr | awk -F': ' '/^BootOrder:/ {print $2}')"
  # Xay dung BootOrder moi: Ubuntu truoc, sau do Windows (neu co), roi cac muc con lai
  NEW_ORDER="$UBUNTU_ID"
  if [[ -n "$WIN_ID" && "$WIN_ID" != "$UBUNTU_ID" ]]; then
    NEW_ORDER="${NEW_ORDER},${WIN_ID}"
  fi
  IFS=',' read -ra PARTS <<< "$CURRENT_ORDER"
  for p in "${PARTS[@]}"; do
    if [[ "$p" != "$UBUNTU_ID" && "$p" != "$WIN_ID" && -n "$p" ]]; then
      NEW_ORDER="${NEW_ORDER},${p}"
    fi
  done
  efibootmgr -o "$NEW_ORDER" >/dev/null
  echo "  [OK] Da dat BootOrder moi: $NEW_ORDER (Ubuntu -> Windows)"
else
  echo "  [WARN] Khong tim thay muc Ubuntu trong efibootmgr."
fi

echo "[2/3] Don muc bo cai tam & cau hinh /etc/default/grub de hien menu Dual-Boot (5 giay + os-prober)..."
if [[ -f /etc/grub.d/42_win11_nvme_installer ]]; then
  rm -f /etc/grub.d/42_win11_nvme_installer
  echo "  [OK] Da go muc tam 'CAI WINDOWS 11 25H2 (Tu SSD NVMe)' khoi GRUB."
fi
mapfile -t TMP_NVME_IDS < <(efibootmgr | awk '/Cai Windows 11 \(NVMe\)/ {sub(/^Boot/, "", $1); sub(/\*$/, "", $1); print $1}')
for bid in "${TMP_NVME_IDS[@]}"; do
  efibootmgr -b "$bid" -B >/dev/null || true
done

cp -a /etc/default/grub /etc/default/grub.bak.pre-dualboot

sed -i 's/^GRUB_TIMEOUT_STYLE=.*/GRUB_TIMEOUT_STYLE=menu/' /etc/default/grub
sed -i 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=5/' /etc/default/grub

if grep -q '^#\?GRUB_DISABLE_OS_PROBER=' /etc/default/grub; then
  sed -i 's/^#\?GRUB_DISABLE_OS_PROBER=.*/GRUB_DISABLE_OS_PROBER=false/' /etc/default/grub
else
  echo 'GRUB_DISABLE_OS_PROBER=false' >> /etc/default/grub
fi

echo "[3/3] Dang chay update-grub de quet Windows 11..."
update-grub

echo ""
echo "======================================================================"
echo "[OK] HOAN TAT! Khi khoi dong lai se co menu chon Ubuntu / Windows 11."
echo "LUU Y QUAN TRONG TRONG WINDOWS 11:"
echo "  Mo Command Prompt (Run as Administrator) trong Windows 11 va chay:"
echo "    powercfg /h off"
echo "  (Tat Fast Startup de Ubuntu doc/ghi o 'luu file' NTFS khong bi loi khoa o!)"
echo "======================================================================"
