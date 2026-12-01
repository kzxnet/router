#!/bin/sh
# ==================================================================
# cloudflared 守护脚本  (padavan / MT7621A 等 mipsle 路由)
# ==================================================================
# 用法:
#   sh cf.sh                           令牌来自 /etc/storage/.cf_token
#   sh cf.sh 'eyJ...'                  令牌作为第一个参数
#   TUNNEL_TOKEN='eyJ...' sh cf.sh     令牌来自环境变量(推荐写进 crontab)
#
# crontab 一行(每分钟保活, 令牌放这里不进脚本):
#   * * * * * TUNNEL_TOKEN='eyJ...' sh /etc/storage/cf.sh >/dev/null 2>&1
#
# 文件:
#   <硬盘>/cf/cloudflared    缓存副本, 重启后直接复用, 不用重下
#   /tmp/cloudflared         实际运行副本(tmpfs, 重启即失)
#   /etc/storage/.cf_token   令牌文件(可选)
#   /tmp/cf.log              日志, 超 1MB 自动清空
#   /tmp/cf.pid              防并发标记
#
# 下载源说明(已实测, 文件均为 6065996 字节 / MIPS ELF / UPX):
#   fastly.jsdelivr.net       主源, CDN 加速, 国内通常最快
#   gh-proxy.com             备源, 已在路由器上完整下载成功
#   cdn.jsdelivr.net         备源, 与 fastly 同一 CDN 的另一节点
#   raw.githubusercontent.com 直连超时, 只作最后兜底
# 注意: jsdelivr 两个源单文件上限 20MB, 本文件 5.8MB 没问题;
#       以后若换成未压缩的 30MB+ 版本, jsdelivr 会拒, 靠 gh-proxy 兜
# ==================================================================

CF_PATH=kzxnet/router/main/padavan/cf/cloudflared
URLS="https://fastly.jsdelivr.net/gh/kzxnet/router@master/padavan/cf/cloudflared https://gh-proxy.com/https://raw.githubusercontent.com/$CF_PATH https://cdn.jsdelivr.net/gh/kzxnet/router@main/padavan/cf/cloudflared https://raw.githubusercontent.com/$CF_PATH"

CF_BIN=/tmp/cloudflared
CF_LOG=/tmp/cf.log
CF_PID=/tmp/cf.pid
CF_TOKEN_FILE=/etc/storage/.cf_token
SIZE_MIN=2097152

log() { echo "[cf] $*"; }

# ---------- 0. 找一个可用的大容量盘做缓存 ----------
CF_DISK_DIR=""
for d in /media/AiDisk_a1 /media/AiDisk_a2 /media/AiDisk_a3 /mnt/sda1 /mnt/usb; do
  if [ -d "$d" ]; then
    CF_DISK_DIR="$d/cf"
    break
  fi
done

# ---------- 1. 防止 cron 重叠执行 ----------
if [ -f "$CF_PID" ]; then
  OLD=$(cat "$CF_PID" 2>/dev/null)
  if [ -n "$OLD" ] && kill -0 "$OLD" 2>/dev/null; then
    log "另一个实例(pid $OLD)正在跑, 退出"
    exit 0
  fi
  rm -f "$CF_PID"
fi
echo $$ > "$CF_PID"

# ---------- 2. 准备二进制 ----------
get_bin() {
  if [ -x "$CF_BIN" ] && "$CF_BIN" --version >/dev/null 2>&1; then
    VER=$("$CF_BIN" --version 2>/dev/null | head -1)
    log "已就绪: $VER"
    return 0
  fi

  # 2a. 硬盘缓存
  if [ -n "$CF_DISK_DIR" ] && [ -f "$CF_DISK_DIR/cloudflared" ]; then
    SZ=$(wc -c < "$CF_DISK_DIR/cloudflared" 2>/dev/null)
    if [ -n "$SZ" ] && [ "$SZ" -gt "$SIZE_MIN" ]; then
      log "发现硬盘缓存 ${SZ} 字节, 直接复用"
      cp "$CF_DISK_DIR/cloudflared" "$CF_BIN" 2>/dev/null
      chmod +x "$CF_BIN" 2>/dev/null
      if "$CF_BIN" --version >/dev/null 2>&1; then
        VER=$("$CF_BIN" --version 2>/dev/null | head -1)
        log "缓存可用: $VER"
        return 0
      fi
      log "缓存无法执行, 丢弃重下"
      rm -f "$CF_BIN"
    fi
  fi

  # 2b. 多源下载
  for u in $URLS; do
    log "下载: $u"
    rm -f /tmp/cf.dl
    curl -k -L --connect-timeout 10 -m 300 -o /tmp/cf.dl "$u" >/dev/null 2>&1
    if [ ! -s /tmp/cf.dl ]; then
      log "  失败: 空文件/连接失败"
      continue
    fi
    SZ=$(wc -c < /tmp/cf.dl)
    if [ "$SZ" -lt "$SIZE_MIN" ]; then
      log "  失败: 只有 ${SZ} 字节, 像是错误页"
      rm -f /tmp/cf.dl
      continue
    fi
    chmod +x /tmp/cf.dl
    mv /tmp/cf.dl "$CF_BIN"
    if ! "$CF_BIN" --version >/dev/null 2>&1; then
      log "  失败: 文件无法执行, 架构不对或已损坏"
      rm -f "$CF_BIN"
      continue
    fi
    VER=$("$CF_BIN" --version 2>/dev/null | head -1)
    log "  成功: $VER  (${SZ} 字节)"
    if [ -n "$CF_DISK_DIR" ]; then
      mkdir -p "$CF_DISK_DIR" 2>/dev/null
      cp "$CF_BIN" "$CF_DISK_DIR/cloudflared" 2>/dev/null && \
        log "  已缓存到 $CF_DISK_DIR/cloudflared, 下次重启免下载"
    fi
    return 0
  done

  log "全部下载源失败"
  return 1
}

# ---------- 3. 取令牌 ----------
get_token() {
  TOKEN="${TUNNEL_TOKEN:-$1}"
  if [ -z "$TOKEN" ] && [ -f "$CF_TOKEN_FILE" ]; then
    TOKEN=$(tr -d '\r\n ' < "$CF_TOKEN_FILE" 2>/dev/null)
  fi
  case "$TOKEN" in
    eyJ*)
      return 0 ;;
    "")
      log "缺少令牌: 请用 TUNNEL_TOKEN 环境变量 / 第一个参数 / $CF_TOKEN_FILE"
      return 1 ;;
    *)
      log "令牌格式不对(Cloudflare 令牌应以 eyJ 开头), 拒绝启动"
      return 1 ;;
  esac
}

# ---------- 4. 主流程 ----------
ok=1
get_bin || ok=0
get_token || ok=0
rm -f "$CF_PID"

[ "$ok" = "1" ] || exit 1

if ps | grep "cloudflared tunnel" | grep -v grep >/dev/null 2>&1; then
  log "cloudflared 已在运行, 无需重启"
  exit 0
fi

# 日志防占满
if [ -f "$CF_LOG" ]; then
  SZ=$(wc -c < "$CF_LOG" 2>/dev/null)
  [ -n "$SZ" ] && [ "$SZ" -gt 1048576 ] && : > "$CF_LOG"
fi

# 令牌走环境变量, ps 里看不到明文
export TUNNEL_TOKEN="$TOKEN"
log "启动 cloudflared ..."
nohup "$CF_BIN" tunnel --no-autoupdate run >> "$CF_LOG" 2>&1 &

sleep 8

if ps | grep "cloudflared tunnel" | grep -v grep >/dev/null 2>&1; then
  log "启动成功, 日志: $CF_LOG"
  exit 0
fi

log "启动失败, 最后几行日志:"
tail -5 "$CF_LOG" 2>/dev/null
exit 1
