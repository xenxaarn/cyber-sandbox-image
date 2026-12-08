#!/usr/bin/env bash
set -euo pipefail

IMAGE_NAME="cyber-sandbox-image:24.04"
ROOTFS_FILE="rootfs.ext4"
ROOTFS_SIZE="24G"   # Sparse ext4 image (~10-12 GiB used, leaving >12 GiB free inside the microVM)
MOUNT_DIR="/tmp/fc-cyber-rootfs"

echo "[1/4] Building Docker image..."
docker build -t "$IMAGE_NAME" .

echo "[2/4] Creating sparse $ROOTFS_SIZE ext4 image..."
rm -f "$ROOTFS_FILE"
truncate -s "$ROOTFS_SIZE" "$ROOTFS_FILE"
mkfs.ext4 -F "$ROOTFS_FILE"

echo "[3/4] Exporting container filesystem into ext4..."
CID=$(docker create "$IMAGE_NAME")
mkdir -p "$MOUNT_DIR"
mount -o loop "$ROOTFS_FILE" "$MOUNT_DIR"

trap 'umount "$MOUNT_DIR" || true; docker rm -f "$CID" >/dev/null 2>&1 || true' EXIT

docker export "$CID" | tar --numeric-owner --xattrs --xattrs-include='*' -xf - -C "$MOUNT_DIR"

# Ensure Firecracker serial console & DNS resolver work out of the box
mkdir -p "$MOUNT_DIR/etc/systemd/system/serial-getty@ttyS0.service.d"
cat << 'EOF' > "$MOUNT_DIR/etc/systemd/system/serial-getty@ttyS0.service.d/autologin.conf"
[Service]
ExecStart=
ExecStart=-/sbin/agetty --autologin root --noclear %I $TERM
EOF

echo "nameserver 1.1.1.1" > "$MOUNT_DIR/etc/resolv.conf"

umount "$MOUNT_DIR"
docker rm "$CID"
trap - EXIT

echo "[4/4] Done! Built $ROOTFS_FILE (actual disk usage: $(du -h "$ROOTFS_FILE" | cut -f1))"
