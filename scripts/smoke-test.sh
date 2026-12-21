#!/usr/bin/env bash
# Pi 打工流水线冒烟测试：网关探活 -> 纯文本 -> 带工具
# 用法: bash smoke-test.sh [网关地址，默认 http://127.0.0.1:3425]
set -u
GATEWAY="${1:-http://127.0.0.1:3425}"

echo "== 1/3 网关探活 $GATEWAY =="
code=$(curl -s -m 5 -o /dev/null -w '%{http_code}' "$GATEWAY/v1/models" || echo 000)
echo "HTTP $code (200/401=活, 000=没启动)"
if [ "$code" = "000" ]; then
  echo "网关没启动：先启动 Magpie（magpie / magpie tui / magpie web）再重跑"
  exit 1
fi

echo "== 2/3 Pi 纯文本冒烟 =="
out=$(timeout 60 pi -p --no-session --no-tools "只回 PONG" </dev/null 2>&1)
echo "$out"
case "$out" in *PONG*) echo "文本通道 OK";; *) echo "文本通道异常：查 models.json / 环境变量 / 模型 id"; exit 1;; esac

echo "== 3/3 Pi 带工具冒烟 =="
out=$(timeout 120 pi -p --no-session "运行 echo PI_OK 并把输出原样告诉我" </dev/null 2>&1)
echo "$out"
case "$out" in *PI_OK*) echo "工具链 OK，流水线可用";; *) echo "工具链异常"; exit 1;; esac
