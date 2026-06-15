#!/usr/bin/env bash

# OpenWrt 构建 overlay 准备脚本。
# 支持从私有仓库拉取配置，并与本地 files/ 目录合并。

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

OPENWRT_DIR="${1:-${OPENWRT_DIR:-}}"
[ -n "$OPENWRT_DIR" ] || die "用法：$0 <openwrt-dir>"
need_dir "$OPENWRT_DIR"

REPO_URL="${CUSTOM_CONFIG_REPO_URL:-}"
if [ -n "$REPO_URL" ]; then
  BRANCH="${CUSTOM_CONFIG_BRANCH:-main}"
  TOKEN="${CUSTOM_CONFIG_TOKEN:-}"
  REQUIRED="${CUSTOM_CONFIG_REQUIRED:-false}"

  log "从私有仓库拉取 overlay 配置..."
  "$SCRIPT_DIR/fetch-custom-config.sh" "$OPENWRT_DIR" "$REPO_URL" "$BRANCH" "$TOKEN" || {
    case "${REQUIRED,,}" in
      1|true|yes|y)
        die "无法从私有仓库拉取配置，且 CUSTOM_CONFIG_REQUIRED=true"
        ;;
      *)
        warn "无法从私有仓库拉取配置，继续使用本地 files/ 目录"
        ;;
    esac
  }
fi

log "执行标准 overlay 准备阶段..."
"$SCRIPT_DIR/stage-overlay.sh" "$OPENWRT_DIR"

log "Overlay 准备完成"
