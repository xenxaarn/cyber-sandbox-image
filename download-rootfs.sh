#!/usr/bin/env bash
set -euo pipefail

# Usage: ./download-rootfs.sh [owner/repo] [release-tag]
# Auto-detects owner/repo from git remote origin if inside a cloned repo.

REPO="${1:-}"
TAG="${2:-}"

if [ -z "$REPO" ] && command -v git >/dev/null 2>&1 && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  REMOTE_URL=$(git remote get-url origin 2>/dev/null || true)
  REPO=$(echo "$REMOTE_URL" | sed -E 's#^(https?://github\.com/|git@github\.com:)##; s#\.git$##')
fi

REPO="${REPO:-xenxaarn/cyber-sandbox-image}"

SUDO=""; [ "$(id -u)" -ne 0 ] && SUDO="sudo"
if ! command -v zstd >/dev/null 2>&1; then
  echo "Installing zstd..."
  if command -v dnf >/dev/null 2>&1; then
    $SUDO dnf install -y zstd
  elif command -v apt-get >/dev/null 2>&1; then
    $SUDO apt-get update && $SUDO apt-get install -y zstd
  else
    echo "Please install zstd manually and re-run." >&2
    exit 1
  fi
fi

AUTH=(); [ -n "${GH_TOKEN:-}" ] && AUTH=(-H "Authorization: Bearer $GH_TOKEN")

WORKDIR=$(mktemp -d -p .)
trap 'rm -rf "$WORKDIR"' EXIT

echo "[1/3] Downloading release chunks from $REPO..."
if command -v gh >/dev/null 2>&1; then
  if [ -n "$TAG" ]; then
    gh release download "$TAG" --repo "$REPO" --pattern "rootfs.ext4.tar.zst.part-*" --dir "$WORKDIR"
  else
    gh release download --repo "$REPO" --pattern "rootfs.ext4.tar.zst.part-*" --dir "$WORKDIR"
  fi
else
  API_URL="https://api.github.com/repos/$REPO/releases/${TAG:+tags/$TAG}"
  [ -z "$TAG" ] && API_URL="https://api.github.com/repos/$REPO/releases/latest"
  URLS=$(curl -fsSL "${AUTH[@]}" "$API_URL" | grep -oE 'https://github\.com/[^"]+/releases/download/[^"]+/rootfs\.ext4\.tar\.zst\.part-[^"]+')
  if [ -z "$URLS" ]; then
    echo "No rootfs.ext4.tar.zst.part-* assets found in $API_URL"
    exit 1
  fi
  for url in $URLS; do
    echo "Downloading $(basename "$url")..."
    curl -fL --progress-bar -o "$WORKDIR/$(basename "$url")" "$url"
  done
fi

echo "[2/3] Joining and extracting sparse rootfs.ext4..."
cat "$WORKDIR"/rootfs.ext4.tar.zst.part-* | tar --sparse -I zstd -xf -

echo "[3/3] Done! Ready: $(ls -lh rootfs.ext4 | awk '{print $5, $9}') (actual disk usage: $(du -h rootfs.ext4 | cut -f1))"
