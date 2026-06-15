#!/usr/bin/env bash

# 从 overlay usr/bin 目录中选择并安装可执行文件的通用辅助函数。
# 调用方应先 source scripts/common.sh，并在调用 install_detected_binary 前设置
# USR_BIN_DST。OVERLAY_BIN_NAME_MODE 控制输出文件名：
#   candidate  保留被选中候选文件的 basename，通用名称除外
#   preferred  始终使用目录名或压缩包名推导出的 preferred 名称
# OVERLAY_BIN_ARCH 可设为 auto、arm64、x86_64。默认 auto 不按架构加减分。

strip_archive_ext() {
  local name="$1"
  case "$name" in
    *.tar.gz)  name="${name%.tar.gz}" ;;
    *.tar.xz)  name="${name%.tar.xz}" ;;
    *.tar.bz2) name="${name%.tar.bz2}" ;;
    *.tar.zst) name="${name%.tar.zst}" ;;
    *.tgz)     name="${name%.tgz}" ;;
    *.txz)     name="${name%.txz}" ;;
    *.tbz2)    name="${name%.tbz2}" ;;
    *.zip)     name="${name%.zip}" ;;
    *.gz)      name="${name%.gz}" ;;
    *.xz)      name="${name%.xz}" ;;
    *.zst)     name="${name%.zst}" ;;
  esac
  printf '%s\n' "$name"
}

is_archive() {
  local path="$1"
  case "${path,,}" in
    *.tar|*.tar.gz|*.tgz|*.tar.xz|*.txz|*.tar.bz2|*.tbz2|*.tar.zst|*.zip|*.gz|*.xz|*.zst)
      return 0
      ;;
  esac
  return 1
}

extract_archive() {
  local archive="$1"
  local dest="$2"
  local base

  mkdir -p "$dest"
  case "${archive,,}" in
    *.tar.gz|*.tgz)     tar -xzf "$archive" -C "$dest" ;;
    *.tar.xz|*.txz)     tar -xJf "$archive" -C "$dest" ;;
    *.tar.bz2|*.tbz2)   tar -xjf "$archive" -C "$dest" ;;
    *.tar.zst)          tar --zstd -xf "$archive" -C "$dest" ;;
    *.tar)              tar -xf "$archive" -C "$dest" ;;
    *.zip)              unzip -q "$archive" -d "$dest" ;;
    *.gz)
      base="$(basename "${archive%.gz}")"
      gzip -dc "$archive" > "$dest/$base"
      ;;
    *.xz)
      base="$(basename "${archive%.xz}")"
      xz -dc "$archive" > "$dest/$base"
      ;;
    *.zst)
      base="$(basename "${archive%.zst}")"
      zstd -dc "$archive" > "$dest/$base"
      ;;
    *) die "不支持的压缩包：$archive" ;;
  esac
}

candidate_score() {
  local file_path="$1"
  local preferred="$2"
  local info lower_path lower_base score target_arch

  info="$(file -b "$file_path" 2>/dev/null || true)"
  lower_path="${file_path,,}"
  lower_base="$(basename "$lower_path")"
  score=0
  target_arch="${OVERLAY_BIN_ARCH:-auto}"

  case "$lower_base" in
    readme*|license*|copying*|*.md|*.txt|*.json|*.conf|*.service|*.desktop|*.png|*.jpg|*.jpeg|*.gif|*.svg)
      printf '%s\n' -999
      return
      ;;
  esac

  if [[ "$info" == *ELF* ]]; then
    score=$((score + 100))
    if [[ "$target_arch" == "arm64" && ( "${info,,}" == *aarch64* || "${info,,}" == *arm64* ) ]]; then
      score=$((score + 45))
    elif [[ "$target_arch" == "arm64" && "${info,,}" == *arm* ]]; then
      score=$((score + 20))
    elif [[ "$target_arch" == "x86_64" && ( "${info,,}" == *x86-64* || "${info,,}" == *x86_64* || "${info,,}" == *amd64* ) ]]; then
      score=$((score + 45))
    fi
  elif head -c 2 "$file_path" 2>/dev/null | grep -q '^#!'; then
    score=$((score + 65))
  elif [[ "${info,,}" == *script* ]]; then
    score=$((score + 55))
  else
    printf '%s\n' -999
    return
  fi

  [[ "$lower_path" == *linux* ]] && score=$((score + 10))
  [[ "$target_arch" == "arm64" && ( "$lower_path" == *aarch64* || "$lower_path" == *arm64* ) ]] && score=$((score + 25))
  [[ "$target_arch" == "x86_64" && ( "$lower_path" == *x86_64* || "$lower_path" == *x86-64* || "$lower_path" == *amd64* ) ]] && score=$((score + 25))
  [[ "$lower_path" == *windows* || "$lower_path" == *darwin* || "$lower_path" == *macos* ]] && score=$((score - 80))
  [[ "$lower_base" == "${preferred,,}" || "$lower_base" == "${preferred,,}"-* || "$lower_base" == "${preferred,,}"_* ]] && score=$((score + 35))
  [[ "$lower_base" != *.* ]] && score=$((score + 8))
  [ -x "$file_path" ] && score=$((score + 5))

  printf '%s\n' "$score"
}

install_detected_binary() {
  local search_dir="$1"
  local preferred="$2"
  local name_mode="${OVERLAY_BIN_NAME_MODE:-candidate}"
  local best=""
  local best_score=-999
  local file_path score dest_name

  [ -n "${USR_BIN_DST:-}" ] || die "未设置 USR_BIN_DST"

  while IFS= read -r -d '' file_path; do
    score="$(candidate_score "$file_path" "$preferred")"
    if [ "$score" -gt "$best_score" ]; then
      best_score="$score"
      best="$file_path"
    fi
  done < <(find "$search_dir" -type f -print0)

  [ -n "$best" ] && [ "$best_score" -gt 0 ] || die "在 $search_dir 中没有找到可执行二进制或脚本"

  case "$name_mode" in
    preferred)
      dest_name="$preferred"
      ;;
    candidate)
      dest_name="$(basename "$best")"
      case "$dest_name" in
        bin|linux|arm64|aarch64|release)
          dest_name="$preferred"
          ;;
      esac
      ;;
    *)
      die "不支持的 OVERLAY_BIN_NAME_MODE：$name_mode"
      ;;
  esac

  mkdir -p "$USR_BIN_DST"
  cp "$best" "$USR_BIN_DST/$dest_name"
  chmod 0755 "$USR_BIN_DST/$dest_name"
  log "已从 ${best#$search_dir/} 安装 /usr/bin/$dest_name"
}
