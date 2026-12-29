#!/bin/bash
set -Eeuo pipefail

# Harus root
if [ "$EUID" -ne 0 ]; then
  echo "Jalankan script sebagai root!"
  exit 1
fi

# Cek OpenSSH
if ! command -v sshd >/dev/null 2>&1; then
  echo "OpenSSH Server belum terpasang."
  exit 1
fi

# Cek service SSH
if systemctl cat ssh.service >/dev/null 2>&1; then
  SERVICE=ssh
elif systemctl cat sshd.service >/dev/null 2>&1; then
  SERVICE=sshd
else
  echo "Service SSH tidak ditemukan!"
  exit 1
fi

# Input password 2 kali
while true; do
  IFS= read -rsp "Password baru (min. 12 karakter): " PASS; echo
  IFS= read -rsp "Ulangi password: " PASS2; echo

  if [ "$PASS" != "$PASS2" ]; then
    echo "Password tidak sama, coba lagi."
  elif [ "${#PASS}" -lt 12 ]; then
    echo "Password terlalu pendek, coba lagi."
  else
    break
  fi
done

# Backup konfigurasi
CONFIG="/etc/ssh/sshd_config"
BACKUP="${CONFIG}.backup.$(date +%Y%m%d%H%M%S)"
cp -a "$CONFIG" "$BACKUP"

# Aktifkan login root dengan password
TMP=$(mktemp)
{
  echo "PermitRootLogin yes"
  echo "PasswordAuthentication yes"
  echo "PubkeyAuthentication yes"
  echo "UsePAM yes"
  cat "$BACKUP"
} > "$TMP"
cat "$TMP" > "$CONFIG"
rm -f "$TMP"

# Validasi
if ! sshd -t; then
  echo "Konfigurasi SSH error, dikembalikan."
  cp -a "$BACKUP" "$CONFIG"
  exit 1
fi

# Ganti password lalu restart SSH
printf '%s\n' "root:$PASS" | chpasswd
systemctl restart "$SERVICE"

# Ambil port yang aktif di konfigurasi
PORT=$(sshd -T | awk '$1=="port"{print $2}' | paste -sd, -)

echo "================================"
echo "SSH BERHASIL DIKONFIGURASI"
echo "================================"
echo "Username : root"
printf 'Password : %s\n' "$PASS"
echo "Port     : $PORT"
echo "Backup   : $BACKUP"
echo "================================"

unset PASS PASS2
