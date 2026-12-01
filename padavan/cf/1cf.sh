#!/bin/sh
# ============================================================
#  /etc/storage/cf.sh  —— cloudflared 多源下载 + 自动守护
#
#  token 不写在本文件里，改由计划任务传入，本脚本可安全分享。
#
#  计划任务写法（推荐，ps 里也看不到 token）：
#    */1 * * * * TUNNEL_TOKEN='eyJhIjoi...' /etc/storage/cf.sh
#
#  或者（等价，token 作为参数）：
#    */1 * * * * /etc/storage/cf.sh 'eyJhIjoi...'
# ============================================================

# ---------------- 配置区 ----------------

# 你的路由器架构：mipsle / arm64 / amd64 / arm
ARCH="mipsle"

# 二进制落地位置。/tmp 是内存，重启清空，脚本会自动重下
BIN=/tmp/cloudflared
LOG=/tmp/cloudflared.log

# 可选：填了 sha256 就校验（sha256sum /tmp/cloudflared 可得）
SHA256=""

# 多个下载源，一行一个，按顺序尝试，谁先成功用谁
URLS="
https://你的域名/cloudflared-linux-$ARCH
https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-$ARCH
https://ghproxy.net/https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-$ARCH
https://你的备用域名2/cloudflared-linux-$ARCH
"

# ---------------- 以下不用改 ----------------

TMP="$BIN.tmp"
mkdir -p /tmp

log() { echo "$(date '+%F %T') $*" >> "$LOG"; }

# 日志超过 1MB 就截断，防止内存里越写越大
if [ -f "$LOG" ] && [ "$(wc -c < "$LOG")" -gt 1048576 ]; then
    tail -c 262144 "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG"
fi

# ---- token 来源：环境变量 > 第一个参数 > 令牌文件 ----
TOKEN="$TUNNEL_TOKEN"
[ -z "$TOKEN" ] && TOKEN="$1"
if [ -z "$TOKEN" ] && [ -f /etc/storage/.cf_token ]; then
    TOKEN=$(cat /etc/storage/.cf_token | tr -d '\r\n ')
fi

case "$TOKEN" in
    eyJ*)
        ;;
    "")
        log "错误：没有拿到 token。检查计划任务是否写了 TUNNEL_TOKEN='eyJ...'"
        exit 1
        ;;
    *)
        log "错误：token 格式不对（应以 eyJ 开头，且不含空格/换行），实际长度 ${#TOKEN}"
        exit 1
        ;;
esac

# 1. 已经在跑就退出（crontab 每分钟一次，保证不会起多个实例）
if ps | grep -v grep | grep -q "cloudflared"; then
    exit 0
fi

# 2. 文件存在但不可用（半截文件 / 架构不对），删掉重下
if [ -f "$BIN" ]; then
    if [ ! -x "$BIN" ] || ! "$BIN" --version >/dev/null 2>&1; then
        log "本地文件不可用，删除重下"
        rm -f "$BIN"
    fi
fi

# 3. 逐个源尝试下载
if [ ! -x "$BIN" ]; then
    OK=0
    for u in $URLS; do
        log "尝试下载：$u"
        rm -f "$TMP"

        curl -k -L --connect-timeout 8 --max-time 120 --retry 1 \
             -A "Mozilla/5.0" -o "$TMP" "$u" 2>>"$LOG"

        if [ ! -s "$TMP" ]; then
            log "  失败：没有拿到内容"
            rm -f "$TMP"; continue
        fi

        # 防下到 HTML 报错页：UPX 版约 5M，未压约 36M
        SIZE=$(wc -c < "$TMP" | tr -d ' ')
        if [ "$SIZE" -lt 2000000 ]; then
            log "  失败：文件太小（$SIZE 字节，可能是错误页）"
            rm -f "$TMP"; continue
        fi

        if [ -n "$SHA256" ]; then
            REAL=$(sha256sum "$TMP" 2>/dev/null | awk '{print $1}')
            if [ "$REAL" != "$SHA256" ]; then
                log "  失败：sha256 不匹配"
                rm -f "$TMP"; continue
            fi
        fi

        chmod +x "$TMP"
        if ! "$TMP" --version >/dev/null 2>&1; then
            log "  失败：无法执行（架构不对或文件损坏）"
            rm -f "$TMP"; continue
        fi

        mv "$TMP" "$BIN"
        chmod +x "$BIN"
        log "  成功（$SIZE 字节）"
        OK=1
        break
    done

    if [ "$OK" != "1" ]; then
        log "所有下载源均失败，1 分钟后重试"
        exit 1
    fi
fi

# 4. 启动：用环境变量传 token，进程命令行里看不到令牌
#    （--no-autoupdate 必须带：UPX 版自更新会膨胀回 36M 撑爆 /tmp）
export TUNNEL_TOKEN="$TOKEN"
nohup "$BIN" --no-autoupdate tunnel run >>"$LOG" 2>&1 &
sleep 5

if ps | grep -v grep | grep -q "cloudflared"; then
    log "启动成功"
else
    log "启动失败，请查看上面的日志"
    exit 1
fi
