#!/bin/bash

author=QDwbd
red='\e[31m'
yellow='\e[33m'
green='\e[92m'
blue='\e[94m'
cyan='\e[96m'
none='\e[0m'
_red() { echo -e "${red}$*${none}"; }
_blue() { echo -e "${blue}$*${none}"; }
_cyan() { echo -e "${cyan}$*${none}"; }
_green() { echo -e "${green}$*${none}"; }
_yellow() { echo -e "${yellow}$*${none}"; }
_red_bg() { echo -e "\e[41m$*${none}"; }
is_err=$(_red_bg 错误!)
is_warn=$(_red_bg 警告!)
err() {
    echo -e "\n$is_err $*\n"
    [[ $is_dont_auto_exit ]] && return
    exit 1
}
warn() {
    echo -e "\n$is_warn $*\n"
}
load() {
    . "$is_sh_dir/src/$1"
}
_wget() {
    wget "$@"
}
# 只有帮助/版本/状态这类只读命令允许非 root; 其余管理命令必须 root
is_cmd=${args[0]:-main}
case "$is_cmd" in
h | help | --help | v | ver | version | s | status)
    is_readonly_cmd=1
    ;;
esac
if [[ $EUID != 0 && ! $is_readonly_cmd ]]; then
    err "当前非 ${yellow}ROOT用户${none}, 请使用 root 运行此命令."
fi
cmd=$(type -P apt-get || type -P yum)
case $(arch) in
amd64 | x86_64)
    is_arch="amd64"
    ;;
*aarch64* | *armv8*)
    is_arch="arm64"
    ;;
*)
    [[ $is_readonly_cmd ]] || err "此脚本仅支持 64 位系统..."
    ;;
esac
is_core=sing-box
is_core_name=sing-box
is_sh_name=AiMi
is_core_dir=/etc/$is_core
is_core_bin=$is_core_dir/bin/$is_core
is_core_repo=SagerNet/$is_core
is_conf_dir=$is_core_dir/conf
is_log_dir=/var/log/$is_core
is_sh_bin=/usr/local/bin/$is_sh_name
is_sh_dir=$is_core_dir/sh
is_sh_repo=$author/AiMi
is_config_json=$is_core_dir/config.json
is_caddy_bin=/usr/local/bin/caddy
is_caddy_dir=/etc/caddy
is_caddy_repo=caddyserver/caddy
is_caddyfile=$is_caddy_dir/Caddyfile
is_caddy_conf=$is_caddy_dir/$author
# Caddy 服务以 root 运行 (unit 里 HOME=/root), 数据目录固定按服务实际目录算,
# 不随当前 shell 的 HOME/XDG_DATA_HOME 变, 否则找不到证书/卸载删不干净
is_caddy_data=/root/.local/share/caddy
[[ -f /lib/systemd/system/caddy.service ]] && is_caddy_service=1
is_http_port=80
is_https_port=443
is_tls_cer=$is_core_dir/bin/tls.cer
is_tls_key=$is_core_dir/bin/tls.key
# 已有私钥权限过宽时顺手收紧 (仅 root 能改)
if [[ $EUID == 0 && -f "$is_tls_key" ]]; then
    chmod 600 "$is_tls_key"
fi
# 自签证书只在真正需要时生成; core.sh 里如需在别处确保存在可直接调用此函数
ensure_tls_cert() {
    # sing-box generate tls-keypair 生成 ECDSA P-256; 旧的 Ed25519 自签证书在
    # sing-box 1.14 Chrome QUIC 指纹下 Hysteria2 握手会失败, 检测到就换新并备份旧的
    local is_ed25519=
    if [[ -f "$is_tls_cer" && -f "$is_tls_key" ]]; then
        if [[ $(type -P openssl) ]] && openssl x509 -in "$is_tls_cer" -noout -text 2>/dev/null | grep -qi 'ED25519'; then
            # 先生成新证书, 成功后才备份并替换旧的; 生成失败旧证书原样保留
            warn "检测到 Ed25519 自签证书, 重新生成 ECDSA 证书 (旧证书备份为 tls.cer.bak/tls.key.bak)."
            is_ed25519=1
        else
            return 0
        fi
    fi
    # 只剩一个文件时覆盖前先备份现存的那个, 不静默冲掉
    if [[ -f "$is_tls_cer" && ! -f "$is_tls_key" ]]; then
        cp -f "$is_tls_cer" "$is_tls_cer.bak.$(date +%Y%m%d%H%M%S)" || return 1
    elif [[ -f "$is_tls_key" && ! -f "$is_tls_cer" ]]; then
        cp -f "$is_tls_key" "$is_tls_key.bak.$(date +%Y%m%d%H%M%S)" || return 1
    fi
    [[ -x "$is_core_bin" ]] || return 1
    local tls_tmp tls_key_tmp tls_cer_tmp
    mkdir -p "$is_core_dir/bin" "$(dirname "$is_tls_cer")" || return 1
    tls_tmp=$(mktemp "$is_core_dir/bin/.tls.XXXXXX") || return 1
    tls_key_tmp=$(mktemp "$is_core_dir/bin/.tls-key.XXXXXX") || { rm -f "$tls_tmp"; return 1; }
    tls_cer_tmp=$(mktemp "$is_core_dir/bin/.tls-cer.XXXXXX") || { rm -f "$tls_tmp" "$tls_key_tmp"; return 1; }
    "$is_core_bin" generate tls-keypair tls -m 456 >"$tls_tmp" 2>/dev/null
    awk '/BEGIN PRIVATE KEY/,/END PRIVATE KEY/' "$tls_tmp" >"$tls_key_tmp"
    awk '/BEGIN CERTIFICATE/,/END CERTIFICATE/' "$tls_tmp" >"$tls_cer_tmp"
    rm -f "$tls_tmp"
    if [[ ! -s "$tls_key_tmp" || ! -s "$tls_cer_tmp" ]]; then
        rm -f "$tls_key_tmp" "$tls_cer_tmp"
        warn "生成自签证书失败."
        return 1
    fi
    chmod 600 "$tls_key_tmp" || { rm -f "$tls_key_tmp" "$tls_cer_tmp"; return 1; }
    chmod 644 "$tls_cer_tmp" || { rm -f "$tls_key_tmp" "$tls_cer_tmp"; return 1; }
    if [[ $is_ed25519 ]]; then
        local bak_suffix=.bak
        [[ -e "$is_tls_cer.bak" || -e "$is_tls_key.bak" ]] && bak_suffix=".bak.$(date +%Y%m%d%H%M%S)"
        cp -f "$is_tls_cer" "$is_tls_cer$bak_suffix" && chmod 644 "$is_tls_cer$bak_suffix" || { rm -f "$tls_key_tmp" "$tls_cer_tmp"; return 1; }
        cp -f "$is_tls_key" "$is_tls_key$bak_suffix" && chmod 600 "$is_tls_key$bak_suffix" || { rm -f "$tls_key_tmp" "$tls_cer_tmp"; return 1; }
    fi
    mv -f "$tls_key_tmp" "$is_tls_key" || { rm -f "$tls_key_tmp" "$tls_cer_tmp"; return 1; }
    mv -f "$tls_cer_tmp" "$is_tls_cer" || return 1
}
# 只读/查询类命令不生成证书; 只有会新建或改动节点、启动服务的命令才生成
case "$is_cmd" in
main)
    # 核心缺失/损坏时菜单也要能进, 卸载和更新核心不能被证书生成挡住
    ensure_tls_cert || warn "自签证书生成失败 (核心可能缺失或损坏), 菜单中仍可卸载或更新核心."
    ;;
a | add | no-auto-tls | relay | c | config | change | fix | fix-all | start | r | restart | t | test | fix-config.json)
    ensure_tls_cert || err "生成自签证书失败, 请检查 $is_core_bin 是否可用."
    ;;
u | up | update | U | update.sh)
    # 更新时也检测替换 Ed25519 旧证书; 核心还没装时生成不了不拦更新本身
    ensure_tls_cert || warn "自签证书检测/生成失败, 更新继续, 之后添加 TLS 节点时会再生成."
    ;;
esac
if [[ -f "$is_caddy_bin" && -d "$is_caddy_dir" && $is_caddy_service ]]; then
    is_caddy=1
    # 只读/查询命令不修复 unit、不重启 Caddy, 只在会改动系统的命令时做
    case "$is_cmd" in
    h | help | --help | v | ver | version | s | status | i | info | url | ip | log | logerr | debug | get-port | gen | ssss | ss2022 | pbk | generate | check | format | completion)
        is_no_caddy_repair=1
        ;;
    esac
    if [[ ! $is_no_caddy_repair ]] && ! grep -q -- '--adapter caddyfile' /lib/systemd/system/caddy.service; then
        if grep -qF "$is_caddyfile" /lib/systemd/system/caddy.service; then
            # 是 AiMi 的 unit 但缺了 adapter 参数，修复它（写 unit/重启服务，仅 root 做）
            if [[ $EUID == 0 ]]; then
                load systemd.sh
                install_service caddy
                systemctl restart caddy &
            fi
        else
            # 用户自定义的 Caddy unit（不用 AiMi 的 Caddyfile），不改它，只提示
            warn "检测到 Caddy 使用自定义 unit（未用 AiMi 的 Caddyfile），未改动。如需 AiMi 管理 Caddy，请手动将 unit 改为使用 $is_caddyfile。"
        fi
    fi
    if [[ -f "$is_caddyfile" ]]; then
        is_tmp_http_port=$(grep -E '^ {2,}http_port|^http_port' "$is_caddyfile" | grep -E -o '[0-9]+')
        is_tmp_https_port=$(grep -E '^ {2,}https_port|^https_port' "$is_caddyfile" | grep -E -o '[0-9]+')
        [[ $is_tmp_http_port ]] && is_http_port=$is_tmp_http_port
        [[ $is_tmp_https_port ]] && is_https_port=$is_tmp_https_port
    fi
fi
get_run_info() {
    [[ ! $is_core_ver ]] && is_core_ver=$("$is_core_bin" version 2>/dev/null | head -n1 | grep -E -o '[0-9]+\.[0-9]+\.[0-9]+[^ ]*' | head -n1)
    if pgrep -f "$is_core_bin" >/dev/null; then
        is_core_status=$(_green running)
    else
        is_core_status=$(_red_bg stopped)
        is_core_stop=1
    fi
    if [[ $is_caddy ]]; then
        is_caddy_ver=$("$is_caddy_bin" version 2>/dev/null | head -n1 | cut -d " " -f1)
        if pgrep -f "$is_caddy_bin" >/dev/null; then
            is_caddy_status=$(_green running)
        else
            is_caddy_status=$(_red_bg stopped)
            is_caddy_stop=1
        fi
    fi
}
case "$is_cmd" in
main | s | status | v | ver | version | u | up | update | U | update.sh | i | info | url | debug)
    get_run_info
    ;;
esac
load core.sh
[[ -z ${args[0]:-} ]] && args=(main)
main "${args[@]}"