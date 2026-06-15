#!/usr/bin/env bash

set -euo pipefail

project_dir() {
  cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd
}

log() {
  printf '\033[1;34m==>\033[0m %s\n' "$*"
}

warn() {
  printf '\033[1;33mWARN:\033[0m %s\n' "$*" >&2
}

die() {
  printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2
  exit 1
}

need_dir() {
  local dir="$1"
  [ -d "$dir" ] || die "目录不存在：$dir"
}

need_file() {
  local file="$1"
  [ -f "$file" ] || die "文件不存在：$file"
}

config_value() {
  local file="$1"
  local key="$2"

  [ -f "$file" ] || return 0
  awk -F= -v key="$key" '
    $1 == key {
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", $2)
      gsub(/^"|"$/, "", $2)
      print $2
      exit
    }
  ' "$file"
}

detect_target_board() {
  local openwrt_dir="$1"
  local profile_dir="${2:-}"
  local board=""

  board="${TARGET_BOARD:-}"

  if [ -z "$board" ] && [ -n "$profile_dir" ] && [ -f "$profile_dir/target.config" ]; then
    board="$(config_value "$profile_dir/target.config" CONFIG_TARGET_BOARD)"
  fi

  if [ -z "$board" ] && [ -f "$openwrt_dir/.config" ]; then
    board="$(config_value "$openwrt_dir/.config" CONFIG_TARGET_BOARD)"
  fi

  [ -n "$board" ] || die "无法检测 CONFIG_TARGET_BOARD；请传入 profile 目录或设置 TARGET_BOARD"
  printf '%s\n' "$board"
}

detect_kernel_patchver() {
  local openwrt_dir="$1"
  local profile_dir="${2:-}"
  local board
  local makefile
  local kernel_patchver

  board="$(detect_target_board "$openwrt_dir" "$profile_dir")"
  makefile="$openwrt_dir/target/linux/$board/Makefile"
  need_file "$makefile"

  kernel_patchver="$(
    awk -F ':=' '/^KERNEL_PATCHVER:=/ { gsub(/[[:space:]]/, "", $2); print $2; exit }' "$makefile"
  )"

  [ -n "$kernel_patchver" ] || die "无法检测 $board 的 KERNEL_PATCHVER"
  printf '%s\n' "$kernel_patchver"
}
