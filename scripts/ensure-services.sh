#!/usr/bin/env bash
# ensure-services.sh — 3 分钟零词元保活：分层探活、静默自修、连续失败才告警
# 用法：改下面配置区 -> chmod +x -> 手动跑一遍 -> 交给 systemd timer / cron 每 3 分钟跑
# 凭据不要写进本文件；告警命令需要的凭据走环境变量。
set -u

# ===== 配置区（改这里）=====
LOG_FILE="${LOG_FILE:-$HOME/logs/ensure-services.log}"
STATE_DIR="${STATE_DIR:-$HOME/.local/state/ensure-services}"
FAIL_THRESHOLD=3            # 连续失败几轮才告警
# 服务表：每行 "名字|探活URL|启动命令"（启动命令写绝对路径；不需要保活的行删掉）
SERVICES=(
  "pi-web|http://127.0.0.1:<PI_WEB_PORT>/|<PI_WEB_START_COMMAND>"
  "magpie|http://127.0.0.1:3425/| <MAGPIE_START_COMMAND>"
  "opencode|http://127.0.0.1:<OPENCODE_PORT>/|<OPENCODE_START_COMMAND>"
)
# 隧道进程名（pgrep -f 匹配串）与启动命令；不用隧道就把 TUNNEL_MATCH 留空
TUNNEL_MATCH="cloudflared tunnel run"
TUNNEL_START="<TUNNEL_START_COMMAND>"
# 公网地址（只探活记录，不因公网探活失败杀隧道；不需要就留空）
PUBLIC_URLS=(
  "https://pi.example.com/"
  "https://magpie.example.com/"
  "https://opencode.example.com/"
)
# 告警命令（连续失败达阈值时执行，$1 是告警文本；默认只写日志）
# 例：ALERT_CMD='curl -s -X POST "$ALERT_WEBHOOK" -d "$1"'
ALERT_CMD=""
# ===== 配置区结束 =====

mkdir -p "$(dirname "$LOG_FILE")" "$STATE_DIR"
exec 9>"$STATE_DIR/lock"
flock -n 9 || exit 0        # 上一轮还在跑就退出，防打架

log() { printf '%s %s\n' "$(date '+%F %T')" "$*" >>"$LOG_FILE"; }

probe() { # $1=url -> 输出 http_code（000=连不上）
  curl -s -o /dev/null -m 8 -w '%{http_code}' "$1" 2>/dev/null || echo 000
}

fail_count_file="$STATE_DIR/fail_count"
fails=$(cat "$fail_count_file" 2>/dev/null || echo 0)
problems=""

# 1) 本机服务层：000 才重启（401/302/200 都算活）
for entry in "${SERVICES[@]}"; do
  IFS='|' read -r name url start_cmd <<<"$entry"
  code=$(probe "$url")
  if [ "$code" = "000" ]; then
    log "DOWN $name ($url) -> restart"
    nohup bash -c "$start_cmd" >>"$LOG_FILE" 2>&1 &
    sleep 5
    code=$(probe "$url")
    if [ "$code" = "000" ]; then
      problems="$problems $name:still-down"
      log "FAIL $name still 000 after restart"
    else
      log "OK   $name recovered ($code)"
    fi
  fi
done

# 2) 隧道层：进程不在才拉起
if [ -n "$TUNNEL_MATCH" ] && ! pgrep -f "$TUNNEL_MATCH" >/dev/null; then
  log "DOWN tunnel ($TUNNEL_MATCH) -> restart"
  nohup bash -c "$TUNNEL_START" >>"$LOG_FILE" 2>&1 &
  sleep 5
  if pgrep -f "$TUNNEL_MATCH" >/dev/null; then
    log "OK   tunnel recovered"
  else
    problems="$problems tunnel:still-down"
    log "FAIL tunnel still not running after restart"
  fi
fi

# 3) 公网层：只记录。公网不通但本机+隧道都活，多半是 DNS/边缘问题，
#    在本机杀隧道解决不了，不要乱重启。
for url in "${PUBLIC_URLS[@]}"; do
  [ -n "$url" ] || continue
  code=$(probe "$url")
  case "$code" in
    000|502|503|530) log "WARN public $url -> $code (local layers checked above)";;
  esac
done

# 4) 失败计数与告警（静默自修：修好不打扰，连续失败才告警）
if [ -n "$problems" ]; then
  fails=$((fails + 1))
  echo "$fails" >"$fail_count_file"
  log "ROUND fail#$fails problems:$problems"
  if [ "$fails" -ge "$FAIL_THRESHOLD" ] && [ -n "$ALERT_CMD" ]; then
    bash -c "$ALERT_CMD" _ "ensure-services 连续 $fails 轮失败:$problems（日志 $LOG_FILE）" >>"$LOG_FILE" 2>&1 || true
  fi
else
  [ "$fails" -ne 0 ] && log "ROUND recovered after $fails failed round(s)"
  echo 0 >"$fail_count_file"
fi

# 日志防膨胀：超过 5MB 截断保留尾部
if [ -f "$LOG_FILE" ] && [ "$(stat -c%s "$LOG_FILE" 2>/dev/null || echo 0)" -gt 5242880 ]; then
  tail -n 2000 "$LOG_FILE" >"$LOG_FILE.tmp" && mv "$LOG_FILE.tmp" "$LOG_FILE"
fi
exit 0
