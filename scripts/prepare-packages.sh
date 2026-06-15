#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

OPENWRT_DIR="${1:-${OPENWRT_DIR:-}}"
[ -n "$OPENWRT_DIR" ] || die "用法：$0 <openwrt-dir>"
need_dir "$OPENWRT_DIR"

PROJECT_DIR="${PROJECT_DIR:-$(project_dir)}"
PACKAGE_SOURCES="$PROJECT_DIR/feeds/package-sources.conf"
PACKAGES_TO_REMOVE="$PROJECT_DIR/feeds/packages-to-remove.conf"

CUSTOM_DIR="$OPENWRT_DIR/package/custom"
LOCAL_DIR="$OPENWRT_DIR/package/local"
mkdir -p "$CUSTOM_DIR" "$LOCAL_DIR"

remove_if_exists() {
  local path="$1"
  if [ -e "$path" ] || [ -L "$path" ]; then
    rm -rf "$path"
    log "已删除冲突的软件包路径：${path#$OPENWRT_DIR/}"
  fi
}

remove_feed_package_defs() {
  local package_name="$1"
  local search_root makefile package_dir

  for search_root in "$OPENWRT_DIR/feeds" "$OPENWRT_DIR/package/feeds"; do
    [ -d "$search_root" ] || continue

    while IFS= read -r -d '' makefile; do
      grep -Eq "^(PKG_NAME:=${package_name}|define Package/${package_name}([[:space:]/]|$))" "$makefile" || continue
      package_dir="$(dirname "$makefile")"
      remove_if_exists "$package_dir"
    done < <(find "$search_root" -name Makefile -type f -print0)
  done
}

log "移除将由第三方源码替换的内置软件包"
if [ -f "$PACKAGES_TO_REMOVE" ]; then
  while read -r package_name rest; do
    case "${package_name:-}" in
      ""|\#*) continue ;;
    esac
    
    [ -z "${rest:-}" ] || die "packages-to-remove 行无效：$package_name（应只填写软件包名）"
    
    # 从常见 feed 路径移除
    remove_if_exists "$OPENWRT_DIR/feeds/packages/net/$package_name"
    remove_if_exists "$OPENWRT_DIR/package/feeds/packages/$package_name"
    
    # 从 feeds 中移除软件包定义
    remove_feed_package_defs "$package_name"
  done < "$PACKAGES_TO_REMOVE"
else
  warn "未找到 packages-to-remove 配置，跳过软件包移除"
fi

clone_package_source() {
  local name="$1"
  local repo="$2"
  local ref="$3"
  local dest_rel="$4"
  local subdir="$5"
  local clone_dir="$tmp_dir/$name"
  local dest="$OPENWRT_DIR/$dest_rel"
  local src

  log "克隆软件包源码：$name ($ref)"
  if ! git clone --depth 1 --filter=blob:none --branch "$ref" "$repo" "$clone_dir"; then
    warn "$name 的过滤克隆失败，改用普通浅克隆重试"
    rm -rf "$clone_dir"
    git clone --depth 1 --branch "$ref" "$repo" "$clone_dir"
  fi

  if [ "$subdir" = "." ]; then
    src="$clone_dir"
  else
    src="$clone_dir/$subdir"
  fi

  need_dir "$src"
  rm -rf "$dest"
  mkdir -p "$(dirname "$dest")"
  rsync -a --delete --exclude='.git' "$src"/ "$dest"/
}

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

if [ -f "$PACKAGE_SOURCES" ]; then
  while read -r name repo ref dest subdir rest; do
    case "${name:-}" in
      ""|\#*) continue ;;
    esac

    [ -z "${rest:-}" ] || die "$PACKAGE_SOURCES 中 $name 这一行字段过多"
    [ -n "${repo:-}" ] && [ -n "${ref:-}" ] && [ -n "${dest:-}" ] && [ -n "${subdir:-}" ] \
      || die "$name 的软件包源码配置行无效"

    clone_package_source "$name" "$repo" "$ref" "$dest" "$subdir"
  done < "$PACKAGE_SOURCES"
fi

log "复制本地软件包源码"
shopt -s nullglob dotglob

copy_local_package() {
  local pkg="$1"
  local base

  base="$(basename "$pkg")"
  rm -rf "$LOCAL_DIR/$base"
  rsync -a --delete --exclude='.git' "$pkg"/ "$LOCAL_DIR/$base"/
  log "已复制本地软件包：package/local/$base"
}

for pkg in "$PROJECT_DIR"/local-packages/*; do
  base="$(basename "$pkg")"
  case "$base" in
    .gitkeep|README.md) continue ;;
  esac

  if [ -d "$pkg" ]; then
    if [ -f "$pkg/Makefile" ]; then
      copy_local_package "$pkg"
      continue
    fi

    copied_nested=0
    for nested_pkg in "$pkg"/*; do
      [ -d "$nested_pkg" ] || continue
      [ -f "$nested_pkg/Makefile" ] || continue
      copy_local_package "$nested_pkg"
      copied_nested=1
    done

    [ "$copied_nested" -eq 1 ] || die "本地软件包目录中没有找到 Makefile：$pkg"
  else
    warn "忽略非目录的本地软件包项：$pkg"
  fi
done

log "已准备 package/custom 和 package/local 下的软件包源码"
