#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

OPENWRT_DIR="${1:-${OPENWRT_DIR:-}}"
PROFILE_DIR="${2:-${PROFILE_DIR:-}}"
[ -n "$OPENWRT_DIR" ] || die "用法：$0 <openwrt-dir>"
need_dir "$OPENWRT_DIR"

PROJECT_DIR="${PROJECT_DIR:-$(project_dir)}"
target_board="$(detect_target_board "$OPENWRT_DIR" "$PROFILE_DIR")"
kernel_patchver="$(detect_kernel_patchver "$OPENWRT_DIR" "$PROFILE_DIR")"

stage_patches() {
  local src="$1"
  local dst="$2"
  local fallback="${3:-}"

  [ -d "$src" ] || return 0

  if [ ! -d "$dst" ] && [ -n "$fallback" ]; then
    dst="$fallback"
  fi
  need_dir "$dst"

  log "准备内核补丁到 ${dst#$OPENWRT_DIR/}"
  rsync -a --include='*.patch' --exclude='*' "$src"/ "$dst"/
}

apply_openwrt_patches() {
  local src="$1"
  local patch_file

  [ -d "$src" ] || return 0

  while IFS= read -r -d '' patch_file; do
    log "应用 OpenWrt 源码树补丁：${patch_file#$PROJECT_DIR/}"
    patch -d "$OPENWRT_DIR" -p1 --forward < "$patch_file"
  done < <(find "$src" -name '*.patch' -type f -print0 | sort -z)
}

stage_patches \
  "$PROJECT_DIR/patches/kernel/generic" \
  "$OPENWRT_DIR/target/linux/generic/hack-$kernel_patchver" \
  "$OPENWRT_DIR/target/linux/generic/hack"

apply_openwrt_patches \
  "$PROJECT_DIR/patches/kernel/$target_board"
