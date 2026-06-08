#!/bin/bash

# 微信多开脚本 — 一键创建并启动多个微信实例
# Usage:
#   ./wechat_multi.sh                     # 默认多开 1 个（共 2 个微信）
#   ./wechat_multi.sh -n 3                # 多开 3 个（在已有的基础上再+3）
#   ./wechat_multi.sh -a "/Applications/企业微信.app" -n 2

set -euo pipefail

APP=""
COUNT=1

# 解析参数
while getopts "n:a:h" opt; do
  case $opt in
    n) COUNT="$OPTARG" ;;
    a) APP="$OPTARG" ;;
    h)
      echo "用法: $0 [-n 数量] [-a 应用路径]"
      echo "  不传参:      多开 1 个"
      echo "  -n 3:        多开 3 个（在已有副本基础上再增加）"
      echo "  -a PATH:     指定应用（默认微信）"
      exit 0
      ;;
    \?) echo "未知选项: -$OPTARG" >&2; exit 1 ;;
  esac
done

# 默认应用
if [ -z "$APP" ]; then
  APP="/Applications/微信.app"
fi

APP_NAME=$(basename "$APP" .app)

# 获取原 Bundle ID
ORIG_BUNDLE_ID=$(defaults read "$APP/Contents/Info.plist" CFBundleIdentifier 2>/dev/null || \
  /usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$APP/Contents/Info.plist" 2>/dev/null)

if [ -z "$ORIG_BUNDLE_ID" ]; then
  echo "❌ 无法读取应用信息: $APP"
  exit 1
fi

# 找到已有副本的最大编号
MAX_EXISTING=0
for existing in "/Applications/${APP_NAME}_副本"*.app; do
  if [ -d "$existing" ]; then
    BASENAME=$(basename "$existing" .app)
    NUM=${BASENAME##*副本}
    if [[ "$NUM" =~ ^[0-9]+$ ]] && [ "$NUM" -gt "$MAX_EXISTING" ]; then
      MAX_EXISTING=$NUM
    fi
  fi
done

START=$((MAX_EXISTING + 1))

echo "🔍 原始应用: $APP_NAME ($ORIG_BUNDLE_ID)"
echo "📦 已有 ${MAX_EXISTING} 个副本，本次新增 $COUNT 个（编号 ${START} ~ $((START + COUNT - 1))）"
echo ""

for ((i=0; i<COUNT; i++)); do
  NUM=$((START + i))
  COPY_PATH="/Applications/${APP_NAME}_副本${NUM}.app"
  BUNDLE_ID="${ORIG_BUNDLE_ID}${NUM}"

  echo "──────────────────────────────"
  echo "[${NUM}] 创建副本: $COPY_PATH"

  # 1. 复制应用
  cp -R "$APP" "$COPY_PATH"
  echo "   ✅ 复制完成"

  # 2. 修改 Bundle ID
  /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $BUNDLE_ID" "$COPY_PATH/Contents/Info.plist" 2>/dev/null

  # 3. 修改显示名称
  /usr/libexec/PlistBuddy -c "Set :CFBundleName ${APP_NAME}${NUM}" "$COPY_PATH/Contents/Info.plist" 2>/dev/null

  echo "   ✅ Bundle ID → $BUNDLE_ID"

  # 4. 重新签名
  codesign -fs - --deep "$COPY_PATH" 2>/dev/null
  echo "   ✅ 重新签名完成"

  # 5. 后台启动
  EXECUTABLE=$(defaults read "$COPY_PATH/Contents/Info.plist" CFBundleExecutable 2>/dev/null || echo "${APP_NAME}")
  nohup "$COPY_PATH/Contents/MacOS/$EXECUTABLE" > /dev/null 2>&1 &
  echo "   ✅ 已启动 (PID: $!)"
done

echo ""
echo "🎉 全部完成！新增了 $COUNT 个 ${APP_NAME} 副本"
