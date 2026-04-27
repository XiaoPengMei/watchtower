#!/usr/bin/env bash
set -euo pipefail

app_path="${1:-}"
expected_name="Watchtower.app"
destination="/Applications/${expected_name}"

print_usage() {
  cat <<'USAGE'
用法：scripts/install-watchtower.sh /path/to/Watchtower.app

请先完成本地构建，再把生成的 Watchtower.app 路径传给安装脚本。示例：
  scripts/install-watchtower.sh .sisyphus/derivedData/watchtower/Build/Products/Debug/Watchtower.app
USAGE
}

fail() {
  local code="$1"
  shift
  printf '%s\n' "$@" >&2
  exit "${code}"
}

if [[ -z "$app_path" ]]; then
  print_usage >&2
  exit 64
fi

if [[ ! -d "$app_path" ]]; then
  fail 66 "没有找到可安装的 Watchtower.app：${app_path}" "请先运行项目要求的 xcodebuild，或确认传入的是已经构建好的 Watchtower.app 目录。"
fi

if [[ "$(basename "$app_path")" != "${expected_name}" ]]; then
  fail 65 "应用名称不正确：$(basename "$app_path")" "为了避免误装，请传入名称完全为 Watchtower.app 的应用包。"
fi

binary_path="${app_path}/Contents/MacOS/Watchtower"
if [[ ! -f "${binary_path}" ]]; then
  fail 66 "Watchtower.app 中没有找到主程序：Contents/MacOS/Watchtower" "请重新构建应用后再安装。"
fi

if ! file_output="$(/usr/bin/file "${binary_path}" 2>&1)"; then
  fail 74 "无法检查 Watchtower 主程序架构。" "系统返回：${file_output}"
fi

if [[ "${file_output}" != *"arm64"* ]]; then
  fail 65 "Watchtower 主程序不是 arm64 架构。" "检测结果：${file_output}" "这台 Apple Silicon 设备只安装 arm64 构建，请重新用 arm64 目标构建。"
fi

if [[ -e "${destination}" ]]; then
  if ! /bin/rm -rf "${destination}"; then
    fail 77 "无法替换已有的 /Applications/Watchtower.app。" "请关闭 Watchtower 后重试；如果仍然失败，请使用管理员权限运行：" "  sudo scripts/install-watchtower.sh ${app_path}"
  fi
fi

if ! /bin/cp -R "$app_path" "$destination"; then
  fail 77 "无法复制到 /Applications/Watchtower.app。" "这通常是权限不足或目标应用正在运行。请关闭 Watchtower 后重试；必要时使用管理员权限运行：" "  sudo scripts/install-watchtower.sh ${app_path}"
fi

printf 'Watchtower 已安装到：%s\n' "$destination"
printf '架构检查通过：arm64。你现在可以从访达、Spotlight 或启动台打开 Watchtower。\n'
