#!/usr/bin/env bash
# ============================================================
#  TongLu 通途 v1.4 (bash 版)  ——  国内直达 GitHub 等海外站点
#  适用: macOS / Linux / Git Bash（Windows 用 tonglu.ps1）
#  零依赖: 只需系统自带 bash + curl
#  用法:  ./tonglu.sh [站点] [--mode auto|hosts|proxy|mirror|doctor|reset|serve|status|stop]
#  站点:  github(默认) | hf | docker | npm | pypi | google
#  示例:  ./tonglu.sh            # 打通并打开 GitHub
#         ./tonglu.sh doctor     # 网络体检
#         ./tonglu.sh serve      # 常驻后台，每 10 分钟刷新 hosts（AI 接入用）
#         ./tonglu.sh status     # 查后台状态 / stop 停
#         ./tonglu.sh clone owner/repo   # gh-proxy 加速克隆
# ============================================================
set -u
TAG="# TongLu"
HOSTS="/etc/hosts"
GHPROXY="https://gh-proxy.com/"

# Windows(Git Bash) 的 curl 需要跳过吊销检查
CURL_EXTRA=""
case "$(uname 2>/dev/null)" in MINGW*|MSYS*|CYGWIN*) CURL_EXTRA="--ssl-no-revoke";; esac

# ---------- 站点表 ----------
site_hosts() { case "$1" in
  github) echo "github.com codeload.github.com objects.githubusercontent.com raw.githubusercontent.com api.github.com github.githubassets.com avatars.githubusercontent.com user-images.githubusercontent.com camo.githubusercontent.com media.githubusercontent.com";;
  hf)     echo "huggingface.co";;
  docker) echo "registry-1.docker.io auth.docker.io index.docker.io";;
  npm)    echo "registry.npmjs.org";;
  pypi)   echo "pypi.org files.pythonhosted.org";;
  google) echo "www.google.com google.com";;
esac; }
site_mirror() { case "$1" in
  github) echo "$GHPROXY";; hf) echo "https://hf-mirror.com";;
  npm)    echo "https://registry.npmmirror.com";;
  pypi)   echo "https://pypi.tuna.tsinghua.edu.cn";;
  *)      echo "";;
esac; }
site_url() { case "$1" in
  github) echo "https://github.com";; hf) echo "https://huggingface.co";;
  docker) echo "https://hub.docker.com";; npm) echo "https://www.npmjs.com";;
  pypi)   echo "https://pypi.org";; google) echo "https://www.google.com";;
esac; }
site_desc() { case "$1" in
  github) echo "GitHub 主站";; hf) echo "Hugging Face";; docker) echo "Docker Hub";;
  npm) echo "npm";; pypi) echo "Python 包";; google) echo "Google";;
esac; }
is_site() { case "$1" in github|hf|docker|npm|pypi|google) return 0;; *) return 1;; esac; }
is_mode() { case "$1" in auto|hosts|proxy|mirror|doctor|reset|serve|stop|status|serve-loop) return 0;; *) return 1;; esac; }

# ---------- 工具函数 ----------
https_ok() { # url -> 0=通
  curl -s $CURL_EXTRA -o /dev/null -r 0-0 --connect-timeout 2 --max-time 5 "$1" >/dev/null 2>&1
}
resolve_dns() { # name -> stdout: 每行一个 IP（阿里 DoH，失败回退 doh.pub）
  local name="$1" ep body
  for ep in "https://dns.alidns.com/resolve?name=$name&type=1" \
            "https://doh.pub/dns-query?name=$name&type=1"; do
    body=$(curl -s $CURL_EXTRA -m 5 -H 'accept: application/dns-json' "$ep" 2>/dev/null)
    local ips
    ips=$(printf '%s' "$body" | sed 's/},{/}\n{/g' | grep '"type":1' \
          | grep -oE '"data":"[0-9.]+"' | sed 's/.*"data":"\([0-9.]*\)".*/\1/')
    if [ -n "$ips" ]; then printf '%s\n' "$ips"; return 0; fi
  done
  return 1
}
pick_route() { # 测速选线: 逐个探测 gh 加速前缀，取首个通的（首字节超时 3s）
  local probe="raw.githubusercontent.com/cxj-woshinibaba/tonglu/main/README.md" p
  for p in "" "https://gh-proxy.com/" "https://ghfast.top/" "https://gh-proxy.net/"; do
    if curl -s $CURL_EXTRA -o /dev/null -r 0-0 --connect-timeout 2 --max-time 3 "${p}https://$probe" >/dev/null 2>&1; then
      printf '%s' "$p"; return 0
    fi
  done
  return 1
}
find_local_proxy() { # -> stdout: 端口号
  local p
  for p in 7897 7890 10808 10809 1080 8118 33210; do
    (exec 3<>"/dev/tcp/127.0.0.1/$p") 2>/dev/null && { echo "$p"; return 0; }
  done
  return 1
}
can_write_hosts() { # root 或有免密 sudo
  [ "$(id -u)" -eq 0 ] && return 0
  command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null && return 0
  return 1
}
write_hosts_block() { # stdin: "ip host" 行；写 /etc/hosts（带 TongLu 标记段）
  local tmp block
  tmp=$(mktemp) || return 1
  {
    printf '\n%s TongLu begin %s\n' "$(date '+%Y-%m-%d %H:%M')" "$TAG"
    cat
    printf '%s TongLu end %s\n' "$TAG" "$TAG"
  } > "$tmp"
  if [ "$(id -u)" -eq 0 ]; then cat "$tmp" >> "$HOSTS"
  elif command -v sudo >/dev/null 2>&1; then sudo sh -c "cat '$tmp' >> '$HOSTS'"
  else rm -f "$tmp"; return 1; fi
  rm -f "$tmp"; return 0
}
remove_hosts_block() {
  [ -f "$HOSTS" ] || return 1
  grep -q -F "$TAG" "$HOSTS" || return 1
  local tmp; tmp=$(mktemp) || return 1
  grep -v -F "$TAG" "$HOSTS" > "$tmp"
  if [ "$(id -u)" -eq 0 ]; then mv "$tmp" "$HOSTS"
  elif command -v sudo >/dev/null 2>&1; then sudo cp "$tmp" "$HOSTS" && rm -f "$tmp" && return 0
  else rm -f "$tmp"; return 1; fi
}
flush_dns() { # 尽力而为
  if [ "$(uname)" = "Darwin" ]; then
    dscacheutil -flushcache 2>/dev/null
    sudo killall -HUP mDNSResponder 2>/dev/null
  fi
  command -v resolvectl >/dev/null 2>&1 && resolvectl flush-caches 2>/dev/null
  return 0
}
open_url() {
  local url="$1"
  if [ "$NO_OPEN" = "1" ]; then echo "URL: $url"; return 0; fi
  if [ "$(uname)" = "Darwin" ] && command -v open >/dev/null 2>&1; then open "$url"
  elif command -v xdg-open >/dev/null 2>&1; then xdg-open "$url" >/dev/null 2>&1 &
  else echo "URL: $url"; fi
}
json_str() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }

# ---------- 参数解析 ----------
SITE="github"; MODE="auto"; NO_OPEN=0; JSON=0
POS=""
while [ $# -gt 0 ]; do
  case "$1" in
    --json|-Json)          JSON=1 ;;
    --no-open|-NoOpen)     NO_OPEN=1 ;;
    --mode|-Mode)          MODE="${2:-auto}"; shift ;;
    --mode=*)              MODE="${1#*=}" ;;
    *) POS="$POS${POS:+ }$1" ;;   # 位置参数拼接，支持 "dl <url>" / "clone <repo>"
  esac
  shift
done
# dl / clone / URL 识别
DL_URL=""; CLONE_REPO=""
case "$POS" in
  dl\ *://*)       DL_URL="${POS#dl }" ;;
  clone\ *)        CLONE_REPO="${POS#clone }"; CLONE_REPO="${CLONE_REPO#https://github.com/}" ;;
  *://*)           DL_URL="$POS" ;;
esac

if [ -n "$DL_URL" ]; then
  orig="$DL_URL"
  prefix=$(pick_route || true); prefix="${prefix:-}"
  u="$orig"
  case "$orig" in https://gh-proxy.com/*|https://ghfast.top/*|https://gh-proxy.net/*) ;; *) u="${prefix}$orig";; esac
  out=$(printf '%s' "$orig" | sed -E 's|\?.*$||; s|.*/([^/]+)$|\1|')   # 去 query 再取文件名
  [ -n "$out" ] || out="download.bin"
  echo "通途加速下载（测速选线: ${prefix:-直连}）:"
  echo "  $u"
  echo "  -> $out"
  t0=$SECONDS
  if ! curl -L -f $CURL_EXTRA -o "$out" "$u" 2>/dev/null; then
    echo "$prefix 线路失败，改直连重试…"
    curl -L -f $CURL_EXTRA -o "$out" "$orig" || exit 1
  fi
  dt=$((SECONDS - t0)); [ "$dt" -lt 1 ] && dt=1
  bytes=$(wc -c < "$out" | tr -d ' ')
  mb=$(awk "BEGIN{printf \"%.2f\", $bytes/1048576}")
  spd=$(awk "BEGIN{printf \"%.1f\", $bytes/1048576/$dt}")
  echo "完成: $out ($mb MB, ${dt}s, $spd MB/s)"
  exit 0
fi
if [ -n "$CLONE_REPO" ]; then
  prefix=$(pick_route || true); prefix="${prefix:-}"
  cu="${prefix}https://github.com/$CLONE_REPO"
  echo "通途加速克隆（测速选线: ${prefix:-直连}）: $cu"
  git clone "$cu" || git clone "https://github.com/$CLONE_REPO"
  exit $?
fi
# 单参数 doctor/reset 用法；或站点名
if [ -n "$POS" ]; then
  if is_mode "$POS"; then MODE="$POS"
  elif is_site "$POS"; then SITE="$POS"
  else echo "未知站点: $POS。可选: github, hf, docker, npm, pypi, google"; exit 2; fi
fi
is_mode "$MODE" || { echo "未知模式: $MODE"; exit 2; }
is_site "$SITE" || { echo "未知站点: $SITE"; exit 2; }

# ---------- doctor：体检 ----------
if [ "$MODE" = "doctor" ]; then
  gh=$(https_ok "https://github.com" && echo true || echo false)
  api=$(https_ok "https://api.github.com" && echo true || echo false)
  raw=$(https_ok "https://raw.githubusercontent.com" && echo true || echo false)
  hf=$(https_ok "https://huggingface.co" && echo true || echo false)
  pp=$(find_local_proxy || true)
  adm=$(can_write_hosts && echo true || echo false)
  dns=$(resolve_dns "github.com" | tr '\n' ' ' | sed 's/ $//')
  if [ "$JSON" = "1" ]; then
    printf '{"github":%s,"api":%s,"raw":%s,"hf":%s,"localProxy":%s,"admin":%s,"dns":"%s"}\n' \
      "$gh" "$api" "$raw" "$hf" "${pp:-0}" "$adm" "$(json_str "$dns")"
    exit 0
  fi
  yn() { [ "$1" = "true" ] && echo "通" || echo "不通"; }
  echo "===== 通途体检 ====="
  echo "github.com 直达 : $(yn "$gh")"
  echo "api.github.com  : $(yn "$api")"
  echo "raw.githubusercontent: $(yn "$raw")"
  echo "huggingface.co  : $(yn "$hf")"
  echo "本地代理端口    : ${pp:-无}"
  echo "root/sudo 权限  : $( [ "$adm" = "true" ] && echo "有" || echo "无(写 hosts 需要)")"
  echo "阿里 DoH 解析   : ${dns:-失败}"
  exit 0
fi

# ---------- reset：清掉 hosts 里通途写的条目 ----------
if [ "$MODE" = "reset" ]; then
  if remove_hosts_block; then echo "已清除 hosts 中通途写入的条目。"
  else echo "hosts 无通途条目，或清除需要权限（sudo）。"; fi
  exit 0
fi

# ---------- serve：常驻后台（AI 接入用） ----------
TL_DIR="$HOME/.tonglu"; TL_PID="$TL_DIR/tonglu.pid"; TL_LOG="$TL_DIR/tonglu.log"; TL_EVERY=600
serve_refresh() {
  local lines="" h ips chosen ip main_ok=""
  for h in github.com codeload.github.com raw.githubusercontent.com api.github.com \
           objects.githubusercontent.com github.githubassets.com huggingface.co; do
    ips=$(resolve_dns "$h"); [ -n "$ips" ] || continue
    chosen=""
    for ip in $ips; do
      if curl -s $CURL_EXTRA -o /dev/null -r 0-0 --connect-timeout 1.5 --max-time 3 \
           --resolve "$h:443:$ip" "https://$h/" >/dev/null 2>&1; then chosen="$ip"; break; fi
    done
    [ -n "$chosen" ] || continue
    [ "$h" = "github.com" ] && main_ok=1
    lines="$lines$chosen	$h
"
  done
  # 主站没过 TLS 就不动旧 hosts（否则会把还能用的 github.com 记录删掉）
  if [ "$main_ok" != "1" ]; then
    echo "$(date '+%F %T') refresh: 主站 github.com TLS 未通过，保留旧 hosts"; return 1
  fi
  remove_hosts_block 2>/dev/null
  if printf '%s' "$lines" | write_hosts_block; then
    flush_dns
    echo "$(date '+%F %T') refresh: $(printf '%s' "$lines" | tr '\n' ' ')"
  else
    echo "$(date '+%F %T') refresh: 写 /etc/hosts 需 sudo"
  fi
}
if [ "$MODE" = "serve-loop" ]; then
  while :; do serve_refresh; sleep "$TL_EVERY"; done
  exit 0
fi
if [ "$MODE" = "serve" ]; then
  mkdir -p "$TL_DIR"
  if [ -f "$TL_PID" ] && kill -0 "$(cat "$TL_PID" 2>/dev/null)" 2>/dev/null; then
    echo "通途已在后台运行（pid $(cat "$TL_PID")）。"; exit 0
  fi
  if ! can_write_hosts; then
    echo "写 /etc/hosts 需要 root 或免密 sudo，请用: sudo ./tonglu.sh serve"
    exit 1
  fi
  nohup bash "$0" serve-loop >>"$TL_LOG" 2>&1 &
  echo $! > "$TL_PID"
  sleep 1
  echo "通途已启动后台（pid $(cat "$TL_PID")），每 10 分钟刷新一次 hosts。日志: $TL_LOG"
  exit 0
fi
if [ "$MODE" = "status" ]; then
  if [ -f "$TL_PID" ] && kill -0 "$(cat "$TL_PID" 2>/dev/null)" 2>/dev/null; then
    last=$(tail -1 "$TL_LOG" 2>/dev/null)
    if [ "$JSON" = "1" ]; then
      printf '{"running":true,"pid":%s,"last":"%s"}\n' "$(cat "$TL_PID")" "$(json_str "$last")"
    else
      echo "通途: 后台运行中（pid $(cat "$TL_PID")）"; echo "最近刷新: ${last:-暂无}"
    fi
    exit 0
  fi
  if [ "$JSON" = "1" ]; then printf '{"running":false}\n'
  else echo "通途: 未运行。启动: $0 serve"; fi
  exit 0
fi
if [ "$MODE" = "stop" ]; then
  if [ -f "$TL_PID" ] && kill "$(cat "$TL_PID")" 2>/dev/null; then rm -f "$TL_PID"; echo "已停止后台通途。"
  else rm -f "$TL_PID" 2>/dev/null; echo "通途未在运行。"; fi
  exit 0
fi

# ---------- 主流程 ----------
reachable=$(https_ok "$(site_url "$SITE")" && echo true || echo false)
proxy_port=$(find_local_proxy || true)
hosts_written="false"

# auto 策略：直连 → 本地代理 → hosts(写完自检，失败退代理) → 镜像/说明
effective="$MODE"
if [ "$MODE" = "auto" ]; then
  if [ "$reachable" = "true" ];        then effective="direct"
  elif [ -n "$proxy_port" ];           then effective="proxy"
  elif can_write_hosts;                then effective="hosts"
  else                                      effective="mirror"; fi
fi

desc=$(site_desc "$SITE"); url=$(site_url "$SITE"); mirror=$(site_mirror "$SITE")
result_json() {
  printf '{"site":"%s","desc":"%s","url":"%s","mode":"%s","reachable":%s,"proxy":%s,"hostsWritten":%s,"mirror":"%s"}\n' \
    "$(json_str "$SITE")" "$(json_str "$desc")" "$(json_str "$url")" "$1" \
    "$reachable" "${proxy_port:-0}" "$hosts_written" "$(json_str "$2")"
}
say() { [ "$JSON" = "1" ] || echo "$1"; }

# ---------- 兜底：GitHub 无网页镜像（前缀只加速文件），不拿 gh-proxy 首页糊弄 ----------
FB_URL=""
mirror_mode() {
  if [ "$SITE" = "github" ]; then
    say "[GitHub] 无网页镜像，需要代理；下载用 dl/clone："
    say "  下载文件: tonglu.sh dl <URL>   克隆: tonglu.sh clone owner/repo"
    say "  浏览主站: 开本地代理后运行 tonglu.sh github --mode proxy"
    FB_URL=""
  elif [ -n "$mirror" ]; then
    FB_URL="$mirror"
    [ "$SITE" = "hf" ]   && FB_URL="$mirror${url#https://huggingface.co}"
    [ "$SITE" = "pypi" ] && FB_URL="$mirror/simple"
    say "[$desc] 镜像模式: $FB_URL"
    open_url "$FB_URL"
  else
    FB_URL="$url"
    say "[$desc] 镜像模式: $FB_URL"
    open_url "$FB_URL"
  fi
}
use_proxy_fallback() { # 本地有代理时用它兜底
  export HTTP_PROXY="http://127.0.0.1:$proxy_port" HTTPS_PROXY="http://127.0.0.1:$proxy_port"
  open_url "$url"
}

case "$effective" in
  direct)
    say "[$desc] 网络直达，直接打开 $url"
    open_url "$url"
    [ "$JSON" = "1" ] && result_json "direct" ""
    ;;
  hosts)
    mapfile_lines=""
    first_host=$(site_hosts "$SITE" | awk '{print $1}')
    for h in $(site_hosts "$SITE"); do
      ips=$(resolve_dns "$h")
      [ -n "$ips" ] || continue
      chosen=""
      for ip in $ips; do
        # 用 --resolve 验证该 IP 的 443 可达
        if curl -s $CURL_EXTRA -o /dev/null -r 0-0 --connect-timeout 1.5 --max-time 3 \
             --resolve "$h:443:$ip" "https://$h/" >/dev/null 2>&1; then chosen="$ip"; break; fi
      done
      # 只认真 TLS（--resolve），不退回坏 TCP IP
      [ -n "$chosen" ] || continue
      mapfile_lines="$mapfile_lines$chosen	$h
"
    done
    # 主站没解析出来 == 失败（子域名是锦上添花）
    main_ok=0
    if [ -n "$mapfile_lines" ] && printf '%s\n' "$mapfile_lines" | awk -v h="$first_host" '$2==h{f=1} END{exit !f}'; then main_ok=1; fi
    if [ "$main_ok" != "1" ]; then
      if [ -n "$proxy_port" ]; then
        say "DoH/TLS 全部不通，改走本地代理 127.0.0.1:$proxy_port。"
        use_proxy_fallback
        [ "$JSON" = "1" ] && result_json "proxy" ""
      else
        say "DoH/TLS 全部不通（DNS 污染或线路被断），改用镜像/代理说明。"
        mirror_mode
        [ "$JSON" = "1" ] && result_json "mirror" "$FB_URL"
      fi
    elif { remove_hosts_block 2>/dev/null || true; printf '%s' "$mapfile_lines" | write_hosts_block; }; then
      # 新表建好后再删旧块，避免先删后建失败留空洞
      hosts_written="true"
      flush_dns
      say "[$desc] 已写入 hosts: $(printf '%s' "$mapfile_lines" | tr '\n' ' ')"
      if https_ok "$url"; then
        say "自检: $url 已可直连。"
        open_url "$url"
        [ "$JSON" = "1" ] && result_json "hosts" ""
      elif [ -n "$proxy_port" ]; then
        say "hosts 自检未通过，改走本地代理 127.0.0.1:$proxy_port。"
        use_proxy_fallback
        [ "$JSON" = "1" ] && result_json "proxy" ""
      else
        say "警告: 自检未通过，打不开可试 doctor。"
        open_url "$url"
        [ "$JSON" = "1" ] && result_json "hosts" ""
      fi
    else
      say "写 hosts 需要权限（sudo ./tonglu.sh ...），本次退回直接打开。"
      open_url "$url"
      [ "$JSON" = "1" ] && result_json "direct" ""
    fi
    ;;
  proxy)
    pp_env="${proxy_port:-}"
    [ -z "$pp_env" ] && pp_env=$(printf '%s' "${https_proxy:-${HTTPS_PROXY:-${http_proxy:-${HTTP_PROXY:-}}}}" | sed -E 's|.*:([0-9]+)/?$|\1|')
    export HTTP_PROXY="http://127.0.0.1:$pp_env" HTTPS_PROXY="http://127.0.0.1:$pp_env"
    say "[$desc] 走本地代理 127.0.0.1:$pp_env 打开"
    open_url "$url"
    [ "$JSON" = "1" ] && result_json "proxy" ""
    ;;
  mirror)
    mirror_mode
    [ "$JSON" = "1" ] && result_json "mirror" "$FB_URL"
    ;;
esac
exit 0