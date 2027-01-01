#!/bin/sh
# AnyTLS (anytls-go) 管理脚本 for Alpine Linux / OpenRC
BIN=/usr/local/bin/anytls-server
DIR=/etc/anytls
CONF=$DIR/config
SVC=/etc/init.d/anytls
LOG=/var/log/anytls.log
REPO=anytls/anytls-go

G='\033[32m'; R='\033[31m'; Y='\033[33m'; N='\033[0m'
ok()   { printf "${G}%s${N}\n" "$*"; }
err()  { printf "${R}%s${N}\n" "$*" >&2; }
warn() { printf "${Y}%s${N}\n" "$*"; }
ask()  { printf "%s" "$1"; read -r REPLY || exit 0; }

[ "$(id -u)" = 0 ] || { err "请用 root 运行"; exit 1; }
[ -f /etc/alpine-release ] || { err "此脚本仅支持 Alpine Linux"; exit 1; }

installed() { [ -x "$BIN" ] && [ -f "$CONF" ] && [ -f "$SVC" ]; }
need_installed() { installed || { err "尚未安装"; return 1; }; }

load_conf() {
    PORT=""; PASS=""; VER=""
    [ -f "$CONF" ] && . "$CONF"
}

save_conf() {
    mkdir -p "$DIR"
    ( umask 077; printf 'PORT=%s\nPASS=%s\nVER=%s\n' "$PORT" "$PASS" "$VER" > "$CONF" )
}

download() {
    case "$(uname -m)" in
        x86_64)  ARCH=amd64 ;;
        aarch64) ARCH=arm64 ;;
        *) err "不支持的架构: $(uname -m)"; return 1 ;;
    esac
    apk add --no-cache ca-certificates wget unzip openrc || return 1
    NEW=$(wget -qO- "https://api.github.com/repos/$REPO/releases/latest" \
        | sed -n 's/.*"tag_name": *"v\([^"]*\)".*/\1/p')
    [ -n "$NEW" ] || { err "获取版本号失败 (网络或 GitHub 限流)"; return 1; }
    TMP=$(mktemp -d) || return 1
    if wget -O "$TMP/a.zip" "https://github.com/$REPO/releases/download/v$NEW/anytls_${NEW}_linux_$ARCH.zip" \
        && unzip -o "$TMP/a.zip" -d "$TMP" >/dev/null \
        && install -m 755 "$TMP/anytls-server" "$BIN"; then
        VER=$NEW; rm -rf "$TMP"; ok "已下载 v$VER"
    else
        rm -rf "$TMP"; err "下载或解压失败"; return 1
    fi
}

write_service() {
    cat > "$SVC" <<'EOF'
#!/sbin/openrc-run
name="anytls"
supervisor="supervise-daemon"
command="/usr/local/bin/anytls-server"
output_log="/var/log/anytls.log"
error_log="/var/log/anytls.log"

depend() { need net; }

start_pre() {
    . /etc/anytls/config || return 1
    command_args="-l 0.0.0.0:$PORT -p $PASS"
}
EOF
    chmod 755 "$SVC"
}

port_used() { netstat -lnt 2>/dev/null | awk '{print $4}' | grep -q ":$1\$"; }

input_port() {
    old=$PORT; def=${PORT:-8443}
    while :; do
        ask "监听端口 [默认 $def]: "
        p=${REPLY:-$def}
        case "$p" in *[!0-9]*|??????*) err "请输入 1-65535 的数字"; continue ;; esac
        [ "$p" -ge 1 ] && [ "$p" -le 65535 ] || { err "端口超出范围"; continue; }
        if [ "$p" != "$old" ] && port_used "$p"; then err "端口 $p 已被占用"; continue; fi
        PORT=$p; break
    done
}

input_pass() {
    def=${PASS:-$(head -c 18 /dev/urandom | base64 | tr -d '/+=')}
    while :; do
        ask "连接密码 [默认 $def]: "
        p=${REPLY:-$def}
        case "$p" in *[!A-Za-z0-9._-]*) err "只能用字母、数字和 . _ -"; continue ;; esac
        PASS=$p; break
    done
}

restart_svc() {
    rc-service anytls restart
    sleep 2
    if port_used "$PORT"; then ok "服务运行中"; else err "启动失败，请查看日志: $LOG"; fi
}

show_info() {
    need_installed || return
    load_conf
    IP=$(wget -qO- -T 5 https://api.ipify.org 2>/dev/null)
    [ -n "$IP" ] || IP="服务器IP"
    echo
    echo "版本: v$VER"
    echo "地址: $IP"
    echo "端口: $PORT"
    echo "密码: $PASS"
    ok "链接: anytls://$PASS@$IP:$PORT/?insecure=1#Anytls-Server"
    warn "insecure=1 表示客户端不验证证书；记得放行 TCP $PORT"
}

do_install() {
    load_conf
    input_port
    input_pass
    download || return
    save_conf
    write_service
    rc-update add anytls default >/dev/null
    restart_svc
    show_info
}

do_update() {
    need_installed || return
    load_conf
    download || return
    save_conf
    restart_svc
}

do_modify() {
    need_installed || return
    load_conf
    input_port
    input_pass
    save_conf
    restart_svc
    show_info
}

do_uninstall() {
    ask "确认卸载? [y/N]: "
    case "$REPLY" in y|Y) ;; *) return ;; esac
    rc-service anytls stop 2>/dev/null
    rc-update del anytls default 2>/dev/null
    rm -rf "$BIN" "$SVC" "$DIR" "$LOG"
    ok "已卸载"
}

status_line() {
    if ! installed; then warn "状态: 未安装"
    elif rc-service anytls status >/dev/null 2>&1; then load_conf; ok "状态: 运行中 (v$VER, 端口 $PORT)"
    else err "状态: 已停止"
    fi
}

while :; do
    echo
    echo "===== AnyTLS 管理 (Alpine) ====="
    status_line
    cat <<'EOF'
--------------------------------
 1) 安装 / 重装      2) 更新版本
 3) 修改端口和密码   4) 查看连接信息
 5) 启动             6) 停止
 7) 重启             8) 查看日志
 9) 卸载             0) 退出
--------------------------------
EOF
    ask "请选择 [0-9]: "
    case "$REPLY" in
        1) do_install ;;
        2) do_update ;;
        3) do_modify ;;
        4) show_info ;;
        5) need_installed && rc-service anytls start ;;
        6) need_installed && rc-service anytls stop ;;
        7) need_installed && { load_conf; restart_svc; } ;;
        8) if [ -f "$LOG" ]; then tail -n 30 "$LOG"; else warn "暂无日志"; fi ;;
        9) do_uninstall ;;
        0) exit 0 ;;
        *) err "无效选项" ;;
    esac
done
