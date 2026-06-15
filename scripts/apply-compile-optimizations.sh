#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

OPENWRT_DIR="${1:-${OPENWRT_DIR:-}}"
[ -n "$OPENWRT_DIR" ] || die "用法：$0 <openwrt-dir>"
need_dir "$OPENWRT_DIR"

TARGET_MK="$OPENWRT_DIR/include/target.mk"
need_file "$TARGET_MK"

ARCH_CFLAGS="${OPENWRT_ARCH_CFLAGS:-}"

log "应用编译优化"
log "将 include/target.mk 中默认 -Os 优化替换为 -O2"
sed -i -E 's/(^|[[:space:]])-Os([[:space:]]|$)/\1-O2\2/g' "$TARGET_MK"

if [ -n "$ARCH_CFLAGS" ] && grep -q -- '-mcpu=generic' "$TARGET_MK"; then
  log "将通用 ARMv8 CPU 参数替换为 ${ARCH_CFLAGS}"
  sed -i "s,-mcpu=generic,${ARCH_CFLAGS},g" "$TARGET_MK"
elif [ -n "$ARCH_CFLAGS" ]; then
  warn "include/target.mk 中没有找到 -mcpu=generic，架构 CFLAG 未修改"
else
  log "未请求架构专用 CFLAGS"
fi

log "编译优化已应用"
