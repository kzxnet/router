#!/bin/sh
# ==================================================================
# cloudflared 守护脚本  (padavan / MT7621A 等 mipsle 路由)
# ==================================================================
# 一键安装(落地脚本 + 写 crontab + 存闪存, 一步到位):
#   curl -fkSL 'https://cp.x360.cc.cd/api/s/Jo13O9/cf.sh?down=true' | sh -s -- --install
#   带令牌一起装:
#   curl -fkSL 'https://cp.x360.cc.cd/api/s/Jo13O9/cf.sh?down=true' | sh -s -- --install --token 'eyJ...'
#
# 其它用法:
#   sh /etc/storage/cf.sh              保活(日常由 cron 调用)
#   sh /etc/storage/cf.sh 'eyJ...'     临时用指定令牌跑一次
#
# 文件:
#   /etc/storage/cf.sh        脚本本体(安装后落地在此)
#   /etc/storage/.cf_token    令牌文件
#   <硬盘>/cf/cloudflared     二进制缓存, 重启后免重下
#   /tmp/cloudflared          运行副本(tmpfs, 重启即失)
#   /tmp/cf.log               日志, 超 1MB 自动清空
#
# 下载源(已实测, 文件均为 6065996 字节 / MIPS ELF / UPX):
#   fastly.jsdelivr.net       主源
#   gh-proxy.com             备源
#   cdn.jsdelivr.net         备源
#   raw.githubusercontent.com 直连超时, 只作兜底
# ==================================================================

# 分发地址: --install 时用它把脚本自己拉下来落地
SELF_URL="https://cp.x360.cc.cd/api/s/Jo13O9/cf.sh?down=true"

CF_SELF=/etc/storage/cf.sh
CF_PATH=kzxnet/router/main/padavan/cf/cloudflared
URLS="https://fastly.jsdelivr.net/gh/kzxnet/router@master/padavan/cf/cloudflared https://gh-proxy.com/https://raw.githubusercontent.com/$CF_PATH https://cdn.jsdelivr.net/gh/kzxnet/router@main/padavan/cf/cloudflared https://raw.githubusercontent.com/$CF_PATH"

CF_BIN=/tmp/cloudflared
CF_LOG=/tmp/cf.log
CF_PID=/tmp/cf.pid
CF_TOKEN_FILE=/etc/storage/.cf_token
SIZE_MIN=2097152

log() { echo "[cf] $*"; }

# ---------- 参数 ----------
INSTALL=0
ARG_TOKEN=""
while [ $# -gt 0 ]; do
  case "$1" in
    --install|-i) INSTALL=1 ;;
    --token|-t)   shift; ARG_TOKEN="$1" ;;
    --*)          ;;
    *)            [ -z "$ARG_TOKEN" ] && ARG_TOKEN="$1" ;;
  esac
  shift
done

# ---------- 缓存盘 ----------
CF_DISK_DIR=""
for d in /media/AiDisk_a1 /media/AiDisk_a2 /media/AiDisk_a3 /mnt/sda1 /mnt/usb; do
  if [ -d "$d" ]; then CF_DISK_DIR="$d/cf"; break; fi
done

# ---------- 防并发 ----------
if [ -f "$CF_PID" ]; then
  OLD=$(cat "$CF_PID" 2>/dev/null)
  if [ -n "$OLD" ] && kill -0 "$OLD" 2>/dev/null; then
    log "另一个实例(pid $OLD)正在跑, 退出"
    exit 0
  fi
  rm -f "$CF_PID"
fi
echo $$ > "$CF_PID"

# ---------- 安装 ----------
do_install() {
  log "===== 安装模式 ====="

  # 1) 把脚本自己落地到 /etc/storage/cf.sh
  if [ -f "$CF_SELF" ] && grep -q "cloudflared" "$CF_SELF" 2>/dev/null; then
    log "脚本已存在: $CF_SELF"
  else
    curl -fkSL --connect-timeout 10 -m 60 -o /tmp/cf.self "$SELF_URL" >/dev/null 2>&1
    SZ=$(wc -c < /tmp/cf.self 2>/dev/null)
    if [ -n "$SZ" ] && [ "$SZ" -gt 2000 ] && sh -n /tmp/cf.self 2>/dev/null && grep -q "do_install" /tmp/cf.self 2>/dev/null; then
      mv /tmp/cf.self "$CF_SELF"
      chmod +x "$CF_SELF"
      log "脚本已落地: $CF_SELF (${SZ} 字节)"
    else
      log "脚本自身下载失败(拿到 ${SZ:-0} 字节), 安装中断"
      rm -f /tmp/cf.self
      rm -f "$CF_PID"
      return 1
    fi
  fi

  # 2) 令牌: 参数优先, 写进独立文件
  if [ -n "$ARG_TOKEN" ]; then
    case "$ARG_TOKEN" in
      eyJ*)
        echo "$ARG_TOKEN" > "$CF_TOKEN_FILE"
        chmod 600 "$CF_TOKEN_FILE" 2>/dev/null
        log "令牌已写入 $CF_TOKEN_FILE"
        ;;
      *)
        log "令牌不是 eyJ 开头, 跳过(可稍后手动填)"
        ;;
    esac
  fi

  # 3) 写 crontab
  #    注意: 该固件的 crontab <文件> 是"追加"语义, 会把同一行写两遍,
  #    所以这里只改存储文件, 然后重启 crond 让它重新加载
  CRON_DIR=/etc/storage/cron/crontabs
  mkdir -p "$CRON_DIR" 2>/dev/null
  CRON_FILE=""
  for f in "$CRON_DIR"/*; do
    [ -f "$f" ] || continue
    case "$f" in *cron.update*) continue ;; esac
    CRON_FILE="$f"
    break
  done
  [ -z "$CRON_FILE" ] && CRON_FILE="$CRON_DIR/admin"

  # 保留原有条目里的 TUNNEL_TOKEN, 免得你手动加的令牌被覆盖
  OLD_TOK=$(grep 'sh /etc/storage/cf.sh' "$CRON_FILE" 2>/dev/null | head -1 | tr ' ' '\n' | grep "TUNNEL_TOKEN=" | head -1)

  grep -v 'sh /etc/storage/cf.sh' "$CRON_FILE" 2>/dev/null > /tmp/cf.cron
  if [ -n "$OLD_TOK" ]; then
    echo "* * * * * $OLD_TOK sh $CF_SELF >/dev/null 2>&1" >> /tmp/cf.cron
  else
    echo "* * * * * sh $CF_SELF >/dev/null 2>&1" >> /tmp/cf.cron
  fi
  awk '!seen[$0]++' /tmp/cf.cron > /tmp/cf.cron2
  cp /tmp/cf.cron2 "$CRON_FILE"
  log "crontab 已写入: $CRON_FILE"
  grep "cf.sh" "$CRON_FILE" 2>/dev/null | sed 's/^/    /'

  # 重启 crond 重新加载(该固件 kill 后会自动拉起)
  for p in $(ps | grep "[c]rond" | awk '{print $1}'); do
    kill "$p" 2>/dev/null
  done
  sleep 2
  if ! ps | grep "[c]rond" >/dev/null 2>&1; then
    /usr/sbin/crond -d8 >/dev/null 2>&1 &
    log "crond 手动拉起"
  fi

  # 4) 存闪存
  if [ -x /sbin/mtd_storage.sh ]; then
    log "写入闪存中(约 10 秒)..."
    sh /sbin/mtd_storage.sh save >/dev/null 2>&1
    log "闪存保存完成"
  fi

  log "===== 安装结束 ====="
}

# ---------- 令牌 ----------
get_token() {
  TOKEN="${TUNNEL_TOKEN:-$ARG_TOKEN}"
  if [ -z "$TOKEN" ] && [ -f "$CF_TOKEN_FILE" ]; then
    TOKEN=$(tr -d '\r\n ' < "$CF_TOKEN_FILE" 2>/dev/null)
  fi
  case "$TOKEN" in
    eyJ*) return 0 ;;
    "")   log "缺少令牌: 请用 --token 传入, 或写入 $CF_TOKEN_FILE"; return 1 ;;
    *)    log "令牌格式不对(应以 eyJ 开头), 拒绝启动"; return 1 ;;
  esac
}

# ---------- 二进制 ----------
get_bin() {
  if [ -x "$CF_BIN" ] && "$CF_BIN" --version >/dev/null 2>&1; then
    VER=$("$CF_BIN" --version 2>/dev/null | head -1); log "已就绪: $VER"; return 0
  fi

  if [ -n "$CF_DISK_DIR" ] && [ -f "$CF_DISK_DIR/cloudflared" ]; then
    SZ=$(wc -c < "$CF_DISK_DIR/cloudflared" 2>/dev/null)
    if [ -n "$SZ" ] && [ "$SZ" -gt "$SIZE_MIN" ]; then
      log "发现硬盘缓存 ${SZ} 字节, 直接复用"
      cp "$CF_DISK_DIR/cloudflared" "$CF_BIN" 2>/dev/null
      chmod +x "$CF_BIN" 2>/dev/null
      if "$CF_BIN" --version >/dev/null 2>&1; then
        VER=$("$CF_BIN" --version 2>/dev/null | head -1); log "缓存可用: $VER"; return 0
      fi
      log "缓存无法执行, 丢弃重下"; rm -f "$CF_BIN"
    fi
  fi

  for u in $URLS; do
    log "下载: $u"
    rm -f /tmp/cf.dl
    curl -k -L --connect-timeout 10 -m 300 -o /tmp/cf.dl "$u" >/dev/null 2>&1
    if [ ! -s /tmp/cf.dl ]; then log "  失败: 空文件/连接失败"; continue; fi
    SZ=$(wc -c < /tmp/cf.dl)
    if [ "$SZ" -lt "$SIZE_MIN" ]; then
      log "  失败: 只有 ${SZ} 字节, 像是错误页"; rm -f /tmp/cf.dl; continue
    fi
    chmod +x /tmp/cf.dl
    mv /tmp/cf.dl "$CF_BIN"
    if ! "$CF_BIN" --version >/dev/null 2>&1; then
      log "  失败: 文件无法执行, 架构不对或已损坏"; rm -f "$CF_BIN"; continue
    fi
    VER=$("$CF_BIN" --version 2>/dev/null | head -1)
    log "  成功: $VER  (${SZ} 字节)"
    if [ -n "$CF_DISK_DIR" ]; then
      mkdir -p "$CF_DISK_DIR" 2>/dev/null
      cp "$CF_BIN" "$CF_DISK_DIR/cloudflared" 2>/dev/null && \
        log "  已缓存到 $CF_DISK_DIR/cloudflared"
    fi
    return 0
  done

  log "全部下载源失败"; return 1
}

# ---------- 主流程 ----------
[ "$INSTALL" = "1" ] && do_install

get_token || { rm -f "$CF_PID"; exit 1; }
get_bin   || { rm -f "$CF_PID"; exit 1; }
rm -f "$CF_PID"

if ps | grep "cloudflared tunnel" | grep -v grep >/dev/null 2>&1; then
  log "cloudflared 已在运行, 无需重启"; exit 0
fi

if [ -f "$CF_LOG" ]; then
  SZ=$(wc -c < "$CF_LOG" 2>/dev/null)
  [ -n "$SZ" ] && [ "$SZ" -gt 1048576 ] && : > "$CF_LOG"
fi

export TUNNEL_TOKEN="$TOKEN"
log "启动 cloudflared ..."
nohup "$CF_BIN" tunnel --no-autoupdate run >> "$CF_LOG" 2>&1 &

sleep 8

if ps | grep "cloudflared tunnel" | grep -v grep >/dev/null 2>&1; then
  log "启动成功, 日志: $CF_LOG"; exit 0
fi

log "启动失败, 最后几行日志:"
tail -5 "$CF_LOG" 2>/dev/null
exit 1
