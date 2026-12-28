#!/usr/bin/env bash
# 自动计算下一个版本号，并同步写入 pubspec.yaml 与 lib/config/app_config.dart。
#
# 规则：
#   - versionName：
#     1) 推送 v* 标签触发（或手动传入版本名参数）：直接使用该标签版本。
#     2) 推送到 main/master 自动发版：若 pubspec.yaml 的版本高于远端最新 v* tag
#        （例如手动把 pubspec 改为 5.1.0 想升次版本），采用 pubspec 版本；
#        否则在最新 tag 基础上 patch + 1（5.0.0 -> 5.0.1）。
#     3) 若算出的 tag 已存在，继续 patch + 1 直到不冲突。
#   - versionCode：默认 10000 + GITHUB_RUN_NUMBER，且不小于 pubspec 当前 versionCode + 1，
#     保证严格单调递增且远大于早期 5 / 500 基线，可直接覆盖安装。
#
# 输出 KEY=VALUE（可直接追加到 GitHub Actions 的 $GITHUB_OUTPUT）：
#   name=<versionName>
#   code=<versionCode>
#   tag=v<versionName>

set -euo pipefail

cd "$(dirname "$0")/.."

PUB_LINE=$(grep -E '^version:[[:space:]]*' pubspec.yaml | head -n 1 | sed -E 's/^version:[[:space:]]*//')
PUB_VER=${PUB_LINE%%+*}
if [[ "$PUB_LINE" == *+* ]]; then
  PUB_CODE=${PUB_LINE#*+}
else
  PUB_CODE=0
fi
[[ "$PUB_CODE" =~ ^[0-9]+$ ]] || PUB_CODE=0

RUN_NUMBER="${GITHUB_RUN_NUMBER:-0}"
[[ "$RUN_NUMBER" =~ ^[0-9]+$ ]] || RUN_NUMBER=0
VERSION_CODE=$((10000 + RUN_NUMBER))
if [ "$PUB_CODE" -ge "$VERSION_CODE" ]; then
  VERSION_CODE=$((PUB_CODE + 1))
fi

normalize_ver() {
  local v="$1"
  v="${v#v}"
  v="${v#V}"
  echo "${v%%+*}"
}

bump_patch() {
  local ver="$1"
  local IFS='.'
  read -r major minor patch _ <<< "$ver"
  major=${major:-0}
  minor=${minor:-0}
  patch=${patch:-0}
  echo "${major}.${minor}.$((patch + 1))"
}

REF_NAME="${1:-${GITHUB_REF_NAME:-}}"
VERSION_NAME=""

if [[ "$REF_NAME" =~ ^v[0-9] ]]; then
  VERSION_NAME=$(normalize_ver "$REF_NAME")
else
  if [ -z "${SKIP_FETCH_TAGS:-}" ]; then
    git fetch --tags --force origin '+refs/tags/*:refs/tags/*' >/dev/null 2>&1 || true
  fi
  LATEST_TAG=$(git tag --list 'v[0-9]*' --sort=-version:refname | head -n 1 || true)
  TAG_VER=$(normalize_ver "$LATEST_TAG")

  if [ -z "$TAG_VER" ]; then
    # 仓库尚无 v* tag：首个自动版本在 pubspec 基础上 patch + 1，
    # 确保高于用户已安装的 5.0.0，App 内检查更新能识别为新版本。
    VERSION_NAME=$(bump_patch "$PUB_VER")
  else
    # sort -V 比较：PUB_VER 排在 TAG_VER 后面说明 pubspec 被手动抬高了大版本
    HIGHER=$(printf '%s\n%s\n' "$TAG_VER" "$PUB_VER" | sort -V | tail -n 1)
    if [ "$HIGHER" = "$PUB_VER" ] && [ "$PUB_VER" != "$TAG_VER" ]; then
      VERSION_NAME="$PUB_VER"
    else
      VERSION_NAME=$(bump_patch "$TAG_VER")
    fi
  fi

  # 远端 tag 冲突避让（本地测试可通过 SKIP_REMOTE_CHECK=1 跳过）
  for _ in $(seq 1 100); do
    TAG_EXISTS=0
    if git rev-parse -q --verify "refs/tags/v$VERSION_NAME" >/dev/null; then
      TAG_EXISTS=1
    elif [ -z "${SKIP_REMOTE_CHECK:-}" ] && [ -n "${GITHUB_ACTIONS:-}" ]; then
      if [ -n "$(git ls-remote --tags origin "refs/tags/v$VERSION_NAME" 2>/dev/null)" ]; then
        TAG_EXISTS=1
      fi
    fi
    if [ "$TAG_EXISTS" -eq 0 ]; then
      break
    fi
    VERSION_NAME=$(bump_patch "$VERSION_NAME")
  done
fi

# 同步写回 pubspec.yaml 与 AppConfig 常量，保证 APK versionCode/versionName、
# 关于页、设置页角标、更新日志高亮、运行日志读取的都是同一新版本。
sed -i.bak -E "s/^version:.*/version: ${VERSION_NAME}+${VERSION_CODE}/" pubspec.yaml
rm -f pubspec.yaml.bak

sed -i.bak -E "s/static const appVersion = '[^']*';/static const appVersion = '${VERSION_NAME}';/" lib/config/app_config.dart
sed -i.bak -E "s/static const appVersionCode = '[^']*';/static const appVersionCode = '${VERSION_CODE}';/" lib/config/app_config.dart
rm -f lib/config/app_config.dart.bak

echo "name=${VERSION_NAME}"
echo "code=${VERSION_CODE}"
echo "tag=v${VERSION_NAME}"
