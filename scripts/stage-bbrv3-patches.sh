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
BBRV3_PATCH_ROOT="${BBRV3_PATCH_ROOT:-$PROJECT_DIR/patches/kernel/bbrv3}"
BBRV3_PATCH_SUBDIR="${BBRV3_PATCH_SUBDIR:-bbr3}"

kernel_patchver="$(detect_kernel_patchver "$OPENWRT_DIR" "$PROFILE_DIR")"

src="$BBRV3_PATCH_ROOT/kernel-$kernel_patchver/$BBRV3_PATCH_SUBDIR"
if [ ! -d "$src" ]; then
  available=""
  if [ -d "$BBRV3_PATCH_ROOT" ]; then
    for patch_dir in "$BBRV3_PATCH_ROOT"/kernel-*; do
      [ -d "$patch_dir" ] || continue
      version="${patch_dir##*/kernel-}"
      [ -n "$available" ] && available="$available, "
      available="$available$version"
    done
  fi
  [ -n "$available" ] || available="none"
  die "在 ${BBRV3_PATCH_ROOT#$PROJECT_DIR/} 下没有适配内核 $kernel_patchver 的本地 BBRv3 补丁集。可用内核版本：$available"
fi

dst="$OPENWRT_DIR/target/linux/generic/backport-$kernel_patchver"
[ -d "$dst" ] || dst="$OPENWRT_DIR/target/linux/generic/backport"
need_dir "$dst"

patch_count="$(find "$src" -maxdepth 1 -type f -name '*.patch' | wc -l | tr -d '[:space:]')"
[ "$patch_count" -gt 0 ] || die "在 ${src#$PROJECT_DIR/} 中没有找到 BBRv3 补丁"

log "为内核 $kernel_patchver 准备 $patch_count 个本地 BBRv3 补丁，目标目录 ${dst#$OPENWRT_DIR/}"
while IFS= read -r -d '' patch_file; do
  cp "$patch_file" "$dst/"
done < <(find "$src" -maxdepth 1 -type f -name '*.patch' -print0 | sort -z)
