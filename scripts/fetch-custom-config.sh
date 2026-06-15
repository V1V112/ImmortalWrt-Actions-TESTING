#!/usr/bin/env bash

# 从私有仓库拉取 OpenWrt overlay 配置。
# 用法：fetch-custom-config.sh <openwrt-dir> <repo-url> [branch] [token]

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"
# shellcheck source=scripts/overlay-bin-common.sh
source "$SCRIPT_DIR/overlay-bin-common.sh"

OPENWRT_DIR="${1:-${OPENWRT_DIR:-}}"
REPO_URL="${2:-}"
BRANCH="${3:-main}"
TOKEN="${4:-${CUSTOM_CONFIG_TOKEN:-}}"

[ -n "$OPENWRT_DIR" ] && [ -n "$REPO_URL" ] || die "用法：$0 <openwrt-dir> <repo-url> [branch] [token]"
need_dir "$OPENWRT_DIR"

TEMP_DIR="${OPENWRT_DIR}/.custom-config-temp"
CLONE_LOG="${OPENWRT_DIR}/.custom-config-clone.log"
DST_ROOT="${OPENWRT_DIR}/files"
USR_BIN_SRC=""
USR_BIN_DST="$DST_ROOT/usr/bin"

cleanup() {
  rm -rf "$TEMP_DIR"
  rm -f "$CLONE_LOG"
}
trap cleanup EXIT

rm -rf "$TEMP_DIR"
mkdir -p "$TEMP_DIR"

AUTH_REPO_URL="$REPO_URL"
DISPLAY_REPO_URL="$REPO_URL"
if [ -n "$TOKEN" ]; then
  if [ -n "${GITHUB_ACTIONS:-}" ]; then
    printf '::add-mask::%s\n' "$TOKEN"
  fi

  if [[ "$REPO_URL" == https://* ]]; then
    AUTH_REPO_URL="${REPO_URL#https://}"
    AUTH_REPO_URL="https://oauth2:${TOKEN}@${AUTH_REPO_URL}"
  fi
fi

echo "正在从 $DISPLAY_REPO_URL（分支：$BRANCH）拉取配置..."
if ! git clone --depth 1 --branch "$BRANCH" "$AUTH_REPO_URL" "$TEMP_DIR" >"$CLONE_LOG" 2>&1; then
  if [ -n "$TOKEN" ]; then
    grep -Fv -- "$TOKEN" "$CLONE_LOG" >&2 || true
  else
    cat "$CLONE_LOG" >&2 || true
  fi
  echo "错误：拉取配置失败，请检查："
  echo "  1. 仓库 URL 是否正确"
  echo "  2. 分支、tag 或引用是否存在"
  echo "  3. 私有仓库 token 是否有效"
  exit 1
fi
rm -f "$CLONE_LOG"

if [ -d "$TEMP_DIR/files" ]; then
  SRC_ROOT="$TEMP_DIR/files"
  echo "检测到仓库结构：使用 files/ 目录"
else
  SRC_ROOT="$TEMP_DIR"
  echo "检测到仓库结构：使用仓库根目录"
fi

mkdir -p "$DST_ROOT"

if [ -d "$SRC_ROOT/usr/bin" ]; then
  USR_BIN_SRC="$SRC_ROOT/usr/bin"
fi

echo "正在合并配置文件..."
find "$SRC_ROOT" -type f \
  ! -path '*/.git/*' \
  ! -path '*/usr/bin/*' \
  ! -name '.git*' \
  ! -name '.gitkeep' \
  ! -name 'README*' \
  ! -name 'LICENSE*' \
  ! -name '*.md' -print0 | while IFS= read -r -d '' src_file; do
  rel_path="${src_file#$SRC_ROOT/}"

  if [ "$SRC_ROOT" = "$TEMP_DIR" ]; then
    case "$rel_path" in
      .git*|README*|LICENSE*|*.md) continue ;;
    esac
  fi

  dst_file="$DST_ROOT/$rel_path"
  mkdir -p "$(dirname "$dst_file")"

  if [ -f "$dst_file" ]; then
    echo "跳过 $rel_path（本地文件优先级更高）"
  else
    cp "$src_file" "$dst_file"
    echo "添加 $rel_path"
  fi
done

if [ -n "$USR_BIN_SRC" ] && [ -d "$USR_BIN_SRC" ]; then
  echo "正在处理 /usr/bin 目录..."

  shopt -s nullglob dotglob
  for item in "$USR_BIN_SRC"/*; do
    base="$(basename "$item")"
    case "$base" in
      .gitkeep|README.md) continue ;;
    esac

    if [ -d "$item" ]; then
      if [ ! -d "$USR_BIN_DST/$base" ]; then
        install_detected_binary "$item" "$base"
      else
        echo "跳过 /usr/bin/$base（本地版本优先级更高）"
      fi
    elif is_archive "$item"; then
      preferred="$(strip_archive_ext "$base")"
      if [ ! -f "$USR_BIN_DST/$preferred" ]; then
        tmp_dir="$(mktemp -d)"
        extract_archive "$item" "$tmp_dir"
        install_detected_binary "$tmp_dir" "$preferred"
        rm -rf "$tmp_dir"
      else
        echo "跳过 /usr/bin/$preferred（本地版本优先级更高）"
      fi
    elif [ -f "$item" ]; then
      if [ ! -f "$USR_BIN_DST/$base" ]; then
        mkdir -p "$USR_BIN_DST"
        cp "$item" "$USR_BIN_DST/$base"
        chmod 0755 "$USR_BIN_DST/$base"
        log "安装 /usr/bin/$base（直接文件）"
      else
        echo "跳过 /usr/bin/$base（本地版本优先级更高）"
      fi
    else
      warn "忽略不支持的 /usr/bin 项：$item"
    fi
  done
  shopt -u nullglob dotglob
fi

echo "配置文件合并完成。"
