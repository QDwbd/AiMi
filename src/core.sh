#!/bin/bash

protocol_list=(
    TUIC
    Trojan
    Hysteria2
    VMess-WS
    VMess-TCP
    VMess-HTTP
    VMess-QUIC
    Shadowsocks
    VMess-H2-TLS
    VMess-WS-TLS
    VLESS-H2-TLS
    VLESS-WS-TLS
    Trojan-H2-TLS
    Trojan-WS-TLS
    VMess-HTTPUpgrade-TLS
    VLESS-HTTPUpgrade-TLS
    Trojan-HTTPUpgrade-TLS
    VLESS-REALITY
    VLESS-HTTP2-REALITY
    Socks
    AnyTLS
    Mixed
    Snell
    ShadowTLS
    Naive
)
ss_method_list=(
    aes-128-gcm
    aes-256-gcm
    chacha20-ietf-poly1305
    xchacha20-ietf-poly1305
    2022-blake3-aes-128-gcm
    2022-blake3-aes-256-gcm
    2022-blake3-chacha20-poly1305
)
mainmenu=(
    "添加配置"
    "添加中转节点"
    "更改配置"
    "查看配置"
    "删除配置"
    "运行管理"
    "更新"
    "卸载"
    "帮助"
    "其他"
    "关于"
)
info_list=(
    "协议 (protocol)"
    "地址 (address)"
    "端口 (port)"
    "用户ID (id)"
    "传输协议 (network)"
    "伪装类型 (type)"
    "伪装域名 (host)"
    "路径 (path)"
    "传输层安全 (TLS)"
    "应用层协议协商 (Alpn)"
    "密码 (password)"
    "加密方式 (encryption)"
    "链接 (URL)"
    "目标地址 (remote addr)"
    "目标端口 (remote port)"
    "流控 (flow)"
    "SNI (serverName)"
    "指纹 (Fingerprint)"
    "公钥 (Public key)"
    "用户名 (Username)"
    "跳过证书验证 (allowInsecure)"
    "拥塞控制算法 (congestion_control)"
    "版本 (version)"
)
change_list=(
    "更改协议"
    "更改端口"
    "更改域名"
    "更改路径"
    "更改密码"
    "更改 UUID"
    "更改加密方式"
    "更改目标地址"
    "更改目标端口"
    "更改密钥"
    "更改 SNI (serverName)"
    "更改伪装网站"
    "更改用户名 (Username)"
)
servername_list=(
    www.amazon.com
    www.ebay.com
    www.paypal.com
    www.cloudflare.com
    dash.cloudflare.com
    aws.amazon.com
)
is_random_ss_method=${ss_method_list[$(shuf -i 4-6 -n1)]}
random_index=$(shuf -i 0-$((${#servername_list[@]} - 1)) -n1)
is_random_servername=${servername_list[$random_index]}

ver_ge() {
    local is_ver_i is_ver_a is_ver_b
    local -a is_ver_v1=(${1//./ }) is_ver_v2=(${2//./ })
    for is_ver_i in 0 1 2; do
        is_ver_a=${is_ver_v1[is_ver_i]:-0}
        is_ver_b=${is_ver_v2[is_ver_i]:-0}
        is_ver_a=${is_ver_a#"${is_ver_a%%[0-9]*}"}
        is_ver_b=${is_ver_b#"${is_ver_b%%[0-9]*}"}
        is_ver_a=${is_ver_a%%[!0-9]*}
        is_ver_b=${is_ver_b%%[!0-9]*}
        [[ -z $is_ver_a ]] && is_ver_a=0
        [[ -z $is_ver_b ]] && is_ver_b=0
        ((10#$is_ver_a > 10#$is_ver_b)) && return 0
        ((10#$is_ver_a < 10#$is_ver_b)) && return 1
    done
    return 0
}

refresh_core_version() {
    is_core_ver=
    [[ -x $is_core_bin ]] && is_core_ver=$($is_core_bin version 2>/dev/null | head -n1 | grep -E -o '[0-9]+\.[0-9]+\.[0-9]+[^ ]*' | head -n1)
    unset is_new_dns
    # 新 DNS 格式 1.12 引入、prefer_go 1.13 引入、旧格式 1.14 移除; 1.13 起统一写新格式.
    # 版本读不到时不猜格式 (is_new_dns 为空), 由调用方按已有配置判断或报错, 避免写坏.
    [[ $is_core_ver ]] && ver_ge "$is_core_ver" 1.13.0 && is_new_dns=1
    return 0
}
refresh_core_version



if [[ ! $is_listen_addr ]]; then
    is_listen_addr='::'
    if [[ ! -r /proc/sys/net/ipv6/conf/all/disable_ipv6 ]]; then
        is_listen_addr='0.0.0.0'
    elif [[ $(cat /proc/sys/net/ipv6/conf/all/disable_ipv6 2>/dev/null) == 1 ]]; then
        is_listen_addr='0.0.0.0'
    elif [[ $(cat /proc/sys/net/ipv6/bindv6only 2>/dev/null) == 1 ]]; then
        is_listen_addr='0.0.0.0'
    fi
fi
# init.sh 读到的实际默认值 (Caddyfile 里的 http/https 端口等), 每轮操作重置时恢复成这个,
# 不能写死 443, 否则非标准端口的 Caddy 会被重置回 443 与实际监听不一致.
is_default_http_port=${is_http_port:-80}
is_default_https_port=${is_https_port:-443}
is_default_tls_key=${is_tls_key:-$is_core_dir/bin/tls.key}
is_default_tls_cer=${is_tls_cer:-$is_core_dir/bin/tls.cer}
msg() {
    echo -e "$@"
}
url_encode() {
    jq -rn --arg v "$1" '$v|@uri'
}
is_valid_host() {
    [[ $1 =~ ^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?(\.[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?)+$ ]]
}
# 目标/落地地址: 域名 (含单标签如 localhost)、IPv4、IPv6
is_valid_addr() {
    [[ $1 =~ ^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?(\.[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?)*$ ]] && return 0
    [[ $1 =~ ^[0-9a-fA-F:]+$ && $1 == *:* ]] && return 0
    return 1
}
# Caddy 受信任证书是否真的可信: 路径在 Caddy 数据目录且未过期.
# 过期/读不到按自签处理 (链接带跳过验证), 并警告; 无 openssl 时无法查, 保持原判定.
cert_is_trusted() {
    [[ $is_tls_cer == $is_caddy_data/* ]] || return 1
    [[ $(type -P openssl) ]] || return 0
    if [[ ! -f $is_tls_cer ]] || ! openssl x509 -in "$is_tls_cer" -noout -checkend 0 &>/dev/null; then
        warn "证书 ($is_tls_cer) 已过期或无法读取, 按自签名证书处理, 请检查 Caddy 续期."
        return 1
    fi
    return 0
}
# 同域名是否已被其他节点占用: TLS 传输节点 (transport.host) 与带证书域名节点
# (certificate_path 含 /域名/) 共用同一个 Caddy 站点文件, 后加的会覆盖先加的.
# 更改自己那个文件不算占用. 找到输出占用文件名.
host_used_by_other() {
    local is_hu_host=${1,,} is_hu_file is_hu_name
    [[ $is_conf_dir && -d $is_conf_dir ]] || return 1
    for is_hu_file in "$is_conf_dir"/*.json; do
        [[ -f $is_hu_file ]] || continue
        is_hu_name=${is_hu_file##*/}
        case $is_hu_name in *dynamic-port-*-link*) continue ;; esac
        [[ $is_change && $is_config_file && $is_hu_name == "$is_config_file" ]] && continue
        if [[ ${is_hu_name,,} == *-"$is_hu_host".json ]] || jq -e --arg h "$is_hu_host" '([.. | objects | (.transport.host // .transport.headers.host // empty) | if type == "array" then .[] else . end] | map(ascii_downcase) | index($h) != null) or ([.. | objects | .certificate_path // empty | select(contains("/" + $h + "/"))] | length > 0)' "$is_hu_file" >/dev/null 2>&1; then
            echo "$is_hu_name"
            return 0
        fi
    done
    return 1
}
# 写操作互斥锁: 两个 AiMi 同时 add/change/del 会互相覆盖配置/Caddy 站点.
# 只读命令不锁. flock 不可用时警告后继续 (不因缺工具锁死全部管理功能).
acquire_lock() {
    [[ $is_aimi_lock_held ]] && return 0
    if [[ ! $(type -P flock) ]]; then
        warn "未找到 flock, 本次操作无并发锁, 请勿同时运行多个 $is_sh_name 写操作."
        return 0
    fi
    mkdir -p "$is_core_dir" || err "无法创建目录: $is_core_dir"
    exec 9>"$is_core_dir/.aimi.lock" || err "无法打开锁文件: $is_core_dir/.aimi.lock"
    flock -n 9 || err "另一个 $is_sh_name 正在执行写操作, 请等它完成后再试."
    # 子进程 (重装时 bash install.sh) 继承此标志, 不与父进程自锁死
    is_aimi_lock_held=1
    export is_aimi_lock_held
}
# 协议版本门槛: Snell 1.14 新增, AnyTLS 1.12 新增. 已知旧核心明确报错不生成;
# 版本读不到时不拦 (写入 check 会兜底), 避免误杀.
check_protocol_version() {
    case ${1,,} in
    snell*)
        if [[ $is_core_ver ]] && ! ver_ge "$is_core_ver" 1.14.0; then
            err "Snell 需要 sing-box >= 1.14.0, 当前版本: $is_core_ver, 请先更新核心."
            return 1
        fi
        ;;
    anytls*)
        if [[ $is_core_ver ]] && ! ver_ge "$is_core_ver" 1.12.0; then
            err "AnyTLS 需要 sing-box >= 1.12.0, 当前版本: $is_core_ver, 请先更新核心."
            return 1
        fi
        ;;
    esac
}
# 清掉上一轮操作留下的单节点状态, 避免第二次添加/更改沿用上次的协议/端口/UUID/密码等.
# is_tls_key/is_tls_cer/is_http_port/is_https_port 是环境默认值, 恢复成 init 读到的实际值.
# 模式标志 (is_gen/is_no_auto_tls/is_main_start/is_no_restart/is_new_install) 不动.
reset_node_state() {
    unset json_str net is_protocol is_users is_json_add is_tls_json is_path_host_json is_servername is_private_key is_public_key port uuid password ss_password ss_method path host door_addr door_port is_socks_user is_socks_pass is_ver is_psk is_handshake is_reality net_type is_cert_domain username is_json_str is_add_out is_new_json is_listen_val is_tmp_https_port is_up_var_set old_host is_use_tls is_install_caddy is_config_name is_config_file is_no_del_msg is_tcp_http is_no_url_tips is_naive_tips is_url is_insecure is_trusted_cert is_can_change is_info_show is_info_str is_color is_flow is_net_type is_type is_info_uuid is_info_net is_tmp_info_port is_vmess_url is_client is_client_type is_client_id_json is_stls_detour is_stls_inner_port is_stls_inner_method is_stls_inner_password is_tls_key_json is_tls_cer_json is_addr is_host_dns is_new_protocol is_auto is_set_new_protocol is_change_id is_old_net is_err_tips is_add_opts is_lower is_tmp_use_type is_change is_dont_show_info relay_net relay_protocol relay_password relay_method relay_port relay_server relay_server_port relay_server_password is_relay_file is_relay_on_node is_relay_inbound is_relay_outbound is_relay_out_tag is_run_fail is_use_port is_use_uuid is_use_host is_use_path is_use_pass is_use_method is_use_door_addr is_use_door_port is_use_socks_user is_use_socks_pass is_use_servername is_use_snell_ver is_use_stls_ver is_use_handshake is_use_domain is_port_exclude is_del_host is_dont_get_ip is_no_manage_msg is_auto_get_config is_test_json is_new_ver latest_ver is_actual_ver is_relay_matches is_relay_out_obj relay_password_j relay_server_j relay_server_password_j relay_method_j is_cert_dir is_cert_crt is_cert_key is_cert_end is_new_port is_new_host is_new_path is_new_pass is_new_uuid is_new_method is_new_door_addr is_new_door_port is_new_servername is_new_proxy_site is_new_private_key is_new_public_key is_change_msg is_file_str is_json_queries is_stls_handshake is_stls_handshake_addr is_stls_handshake_port proxy_site
    is_tls_key=$is_default_tls_key
    is_tls_cer=$is_default_tls_cer
    is_http_port=$is_default_http_port
    is_https_port=$is_default_https_port
}
# 把旧格式 DNS (servers[].address) 迁到新格式, 并修复 dns.final /
# route.default_domain_resolver / dns.rules / outbound domain_resolver 的悬空 tag.
# final 语义不变: 原来没写 final 时默认就是第一个服务器 (含 local), 迁移后仍不写,
# 不能改成第一个非 local 服务器; default_domain_resolver 原来没写也不新加.
# 输入输出都是完整 config JSON 字符串; 不支持的旧写法返回 1 且不输出.
migrate_legacy_dns_json() {
    jq -ce '
      def is_ip: test("^([0-9]{1,3}\\.){3}[0-9]{1,3}$") or contains(":");
      def parse_addr:
        if . == "local" then {type:"local"}
        elif startswith("dhcp://") then
          (.[7:]) as $i | {type:"dhcp"} + (if $i == "" or $i == "auto" then {} else {interface:$i} end)
        elif . == "fakeip" then {type:"fakeip"}
        elif test("^(rcode|hosts)://") then error("unsupported legacy dns")
        else
          (capture("^(?:(?<scheme>[A-Za-z][A-Za-z0-9+.-]*)://)?(?<rest>.+)$")) as $m
          | ($m.scheme // "udp" | ascii_downcase) as $scheme
          | if (["udp","tcp","tls","https","quic","h3"] | index($scheme)) == null then error("unsupported legacy dns scheme") else . end
          | ($m.rest | capture("^(?<hostpart>[^/]*)(?<path>/.*)?$")) as $r
          | (if ($r.hostpart | test("^\\[.*\\](:[0-9]+)?$")) or ($r.hostpart | contains(":") | not) or ($r.hostpart | test("^[^:]+:[0-9]+$")) then ($r.hostpart | capture("^(?:\\[(?<bhost>[^\\]]+)\\]|(?<host>[^:]+))(?::(?<port>[0-9]+))?$") // error("bad legacy dns address")) elif ($r.hostpart | test("^[0-9a-fA-F:.]+$")) then {host:$r.hostpart} else error("bad legacy dns address") end) as $h
          | (($h.bhost // $h.host)) as $server
          | {type:$scheme, server:$server}
            + (if $h.port then {server_port:($h.port|tonumber)} else {} end)
            + (if $scheme == "https" or $scheme == "h3" then {path:($r.path // "/dns-query")} else {} end)
            + (if (["tls","https","quic","h3"] | index($scheme)) and ($server | is_ip | not) then {tls:{server_name:$server}} else {} end)
        end;
      if (.dns.servers | type) != "array" then .
      else
        (.dns.servers |= [
          to_entries[] | .key as $i | .value as $s
          | if ($s | has("address")) then
              (($s.address | tostring | parse_addr) as $n
               | ($s.tag // (if $n.type == "local" then "local" else "dns-\($i+1)" end)) as $tag
               | $n + {tag:$tag}
                 + (if $n.type == "local" then {prefer_go:true} else {} end)
                 + (if $s.address_resolver then {domain_resolver:$s.address_resolver}
                    elif $n.server and ($n.server | is_ip | not) then {domain_resolver:"local"} else {} end)
                 + (if $s.detour then {detour:$s.detour} else {} end)
                 + (if $n.type == "fakeip" then ($s | with_entries(select(.key == "inet4_range" or .key == "inet6_range"))) else {} end))
            else $s end
        ])
        | ([.dns.servers[]?.tag]) as $tags
        | ([.dns.servers[]?.tag | select(. != null)][0] // null) as $first
        | (if (.dns.final as $df | $df and ($tags | index($df))) then .dns.final
           else $first end) as $final
        | if .dns.final then (if $final then .dns.final = $final else del(.dns.final) end) else . end
        | if (([.dns.servers[]? | select(.domain_resolver == "local")] | length) > 0)
             and (([.dns.servers[]?.tag] | index("local")) | not)
          then .dns.servers += [{type:"local",tag:"local",prefer_go:true}] else . end
        | ([.dns.servers[]?.tag]) as $tags2
        | if (.route.default_domain_resolver as $rd | $rd and ($tags2 | index($rd))) then .
          elif ((.route // {}) | has("default_domain_resolver")) then
            (if $final then .route.default_domain_resolver = $final else del(.route.default_domain_resolver) end)
          else . end
        | if (.dns.rules | type) == "array" and $final then
            .dns.rules = (.dns.rules | map(if (.server as $srv | $srv and (($tags2 | index($srv)) | not)) then .server = $final else . end))
          else . end
        | if (.outbounds | type) == "array" and $final then
            .outbounds = (.outbounds | map(
              if (.domain_resolver | type) == "string" and (.domain_resolver as $dr | (($tags2 | index($dr)) | not)) then .domain_resolver = $final
              elif (.domain_resolver | type) == "object" and (.domain_resolver.server as $dr | $dr and (($tags2 | index($dr)) | not)) then .domain_resolver.server = $final
              else . end))
          else . end
      end
    ' <<<"$1"
}
# 校验候选配置: 优先按实际启动方式合并校验 (-c config.json -C conf目录).
# 合并校验失败但改动前基线也失败时, 说明是既有配置问题: 候选单文件通过就放行并警告,
# 否则 fix 一个节点会被其他坏节点永远挡住. 基线通过而候选合并失败则拒绝.
check_json_candidate() {
    local is_cj_dest=$1 is_cj_tmp=$2 is_cj_out is_cj_stage is_cj_base_out
    [[ -x $is_core_bin ]] || return 0
    if [[ $is_cj_dest == "$is_config_json" && -d $is_conf_dir ]]; then
        if is_cj_out=$("$is_core_bin" check -c "$is_cj_tmp" -C "$is_conf_dir" 2>&1); then
            return 0
        fi
        if [[ -f $is_config_json ]] && ! "$is_core_bin" check -c "$is_config_json" -C "$is_conf_dir" >/dev/null 2>&1; then
            if "$is_core_bin" check -c "$is_cj_tmp" >/dev/null 2>&1; then
                warn "现有合并配置校验本就不通过 (与本次改动无关), 已按单文件校验放行, 请尽快修复其他配置."
                return 0
            fi
        fi
        warn "配置未通过 $is_core_name 合并 check, 原配置未改动.${is_cj_out:+\n$is_cj_out}"
        return 1
    fi
    if [[ $(dirname "$is_cj_dest") == "$is_conf_dir" && -d $is_conf_dir ]]; then
        is_cj_stage=$(mktemp -d) || return 1
        local is_cj_f
        for is_cj_f in "$is_conf_dir"/*.json; do
            [[ -e $is_cj_f ]] || continue
            [[ $is_cj_f == "$is_cj_dest" ]] && continue
            # 改名更改 (如改端口): 旧文件写成功后会被删, 校验时排除, 否则新旧文件
            # 同名出站 tag (public_key_*/relay-*) 撞车报 duplicate 拒绝写入
            [[ $is_change && $is_config_file && $(basename "$is_cj_f") == "$is_config_file" && $(basename "$is_cj_dest") != "$is_config_file" ]] && continue
            cp -f "$is_cj_f" "$is_cj_stage/" || { rm -rf "$is_cj_stage"; return 1; }
        done
        cp -f "$is_cj_tmp" "$is_cj_stage/$(basename "$is_cj_dest")" || { rm -rf "$is_cj_stage"; return 1; }
        if [[ -f $is_config_json ]]; then
            is_cj_out=$("$is_core_bin" check -c "$is_config_json" -C "$is_cj_stage" 2>&1)
        else
            is_cj_out=$("$is_core_bin" check -C "$is_cj_stage" 2>&1)
        fi
        if [[ $? == 0 ]]; then
            rm -rf "$is_cj_stage"
            return 0
        fi
        # 基线: 现有 config + conf (含旧版目标文件); 基线也坏则单文件通过放行
        if [[ -f $is_config_json ]]; then
            "$is_core_bin" check -c "$is_config_json" -C "$is_conf_dir" >/dev/null 2>&1
        else
            "$is_core_bin" check -C "$is_conf_dir" >/dev/null 2>&1
        fi
        if [[ $? != 0 ]] && "$is_core_bin" check -c "$is_cj_tmp" >/dev/null 2>&1; then
            rm -rf "$is_cj_stage"
            warn "现有合并配置校验本就不通过 (与本次改动无关), 已按单文件校验放行, 请尽快修复其他配置."
            return 0
        fi
        rm -rf "$is_cj_stage"
        warn "配置未通过 $is_core_name 合并 check, 原配置未改动.${is_cj_out:+\n$is_cj_out}"
        return 1
    fi
    if ! is_cj_out=$("$is_core_bin" check -c "$is_cj_tmp" 2>&1); then
        warn "配置未通过 $is_core_name check, 原配置未改动.${is_cj_out:+\n$is_cj_out}"
        return 1
    fi
}
# 原子写 JSON 配置: 同目录临时文件 -> jq 校验 -> sing-box check (核心存在时) -> 600 -> mv.
# 覆盖已有文件且内容不同时先备份为 .bak (600); 已有 .bak 且与当前文件不同时先把旧
# .bak 改名保留为 .bak.<时间戳>, 不静默冲掉上一份备份. 任一步失败不改动原文件, 返回 1.
write_json_file() {
    local is_wj_dest=$1 is_wj_json=$2 is_wj_dir is_wj_tmp is_wj_out is_wj_bak_old
    is_wj_dir=$(dirname "$is_wj_dest")
    mkdir -p "$is_wj_dir" || return 1
    is_wj_tmp=$(mktemp "$is_wj_dir/.tmp.XXXXXXXX") || return 1
    if ! printf '%s\n' "$is_wj_json" >"$is_wj_tmp"; then
        rm -f "$is_wj_tmp"
        return 1
    fi
    chmod 600 "$is_wj_tmp"
    if ! jq -e . "$is_wj_tmp" >/dev/null 2>&1; then
        rm -f "$is_wj_tmp"
        warn "生成的配置不是有效 JSON, 原配置未改动."
        return 1
    fi
    if ! check_json_candidate "$is_wj_dest" "$is_wj_tmp"; then
        rm -f "$is_wj_tmp"
        return 1
    fi
    if [[ -f $is_wj_dest ]] && ! cmp -s "$is_wj_tmp" "$is_wj_dest" 2>/dev/null; then
        if [[ -f $is_wj_dest.bak ]] && ! cmp -s "$is_wj_dest" "$is_wj_dest.bak" 2>/dev/null; then
            is_wj_bak_old="$is_wj_dest.bak.$(date +%Y%m%d%H%M%S)"
            [[ -e $is_wj_bak_old ]] && is_wj_bak_old="$is_wj_bak_old.$$"
            if ! mv -f "$is_wj_dest.bak" "$is_wj_bak_old"; then
                rm -f "$is_wj_tmp"
                warn "保留旧备份失败, 原配置未改动."
                return 1
            fi
            chmod 600 "$is_wj_bak_old"
        fi
        if ! cp -f "$is_wj_dest" "$is_wj_dest.bak"; then
            rm -f "$is_wj_tmp"
            warn "备份原配置失败, 原配置未改动."
            return 1
        fi
        chmod 600 "$is_wj_dest.bak"
    fi
    if ! mv -f "$is_wj_tmp" "$is_wj_dest"; then
        rm -f "$is_wj_tmp"
        return 1
    fi
}
is_service_running() {
    if systemctl cat "$1" &>/dev/null; then
        systemctl is-active --quiet "$1" 2>/dev/null
    else
        pgrep -x "$1" >/dev/null 2>&1
    fi
}
refresh_status() {
    if is_service_running "$is_core"; then
        is_core_status=$(_green running)
        is_core_stop=
    else
        is_core_status=$(_red_bg stopped)
        is_core_stop=1
    fi
    if [[ $is_caddy ]]; then
        if is_service_running caddy; then
            is_caddy_status=$(_green running)
            is_caddy_stop=
        else
            is_caddy_status=$(_red_bg stopped)
            is_caddy_stop=1
        fi
    fi
}
msg_ul() {
    echo -e "\e[4m$@\e[0m"
}
# 确认: 默认回车继续 (删除类即默认删除), 输入 n 或其他一律取消并返回 1;
# EOF 也取消. 调用方必须检查返回值, 不能输 n 还继续删.
pause() {
    local is_pause_in= is_pause_rc=0
    echo
    if [[ $1 == 'del' ]]; then
        echo -ne "确认删除？回车删除，输入 n 取消："
    else
        echo -ne "回车继续，输入 n 取消："
    fi
    IFS= read -r is_pause_in || is_pause_rc=$?
    echo
    is_pause_in=${is_pause_in//[[:space:]]/}
    if [[ $is_pause_rc != 0 && ! $is_pause_in ]]; then
        msg "已取消."
        return 1
    fi
    case $is_pause_in in
    '') return 0 ;;
    *)
        msg "已取消."
        return 1
        ;;
    esac
}
get_uuid() {
    tmp_uuid=$(cat /proc/sys/kernel/random/uuid)
}
get_ip() {
    [[ $ip || $is_no_auto_tls || $is_gen || $is_dont_get_ip ]] && return
    local ip_line
    ip_line=$(_wget -t 1 -T 5 -4 -qO- https://one.one.one.one/cdn-cgi/trace 2>/dev/null | sed -n 's/^ip=//p' | head -n1)
    [[ -z $ip_line ]] && ip_line=$(_wget -t 1 -T 5 -6 -qO- https://one.one.one.one/cdn-cgi/trace 2>/dev/null | sed -n 's/^ip=//p' | head -n1)
    [[ -z $ip_line ]] && ip_line=$(hostname -I 2>/dev/null | awk '{print $1}')
    [[ $ip_line ]] && ip=$ip_line
    [[ ! $ip ]] && {
        err "获取服务器 IP 失败.."
    }
}
url_addr() {
    [[ $1 == *:* && $1 != \[*\] ]] && echo "[$1]" || echo "$1"
}
get_port() {
    is_count=0
    while :; do
        ((is_count++))
        if [[ $is_count -ge 200 ]]; then
            err "自动获取可用端口失败次数达到 200 次, 请检查端口占用情况."
        fi
        tmp_port=$(shuf -i 445-65535 -n 1)
        [[ ! $(is_test port_used $tmp_port) && $tmp_port != $port ]] && break
    done
}
get_pbk() {
    is_tmp_pbk=($($is_core_bin generate reality-keypair | sed 's/.*://'))
    is_public_key=${is_tmp_pbk[1]}
    is_private_key=${is_tmp_pbk[0]}
}
show_list() {
    # 不用 select: 它会从 stdin 读输入, 和后面的 read 抢, 管道/非 tty 时菜单直接错乱
    local is_sl_i=0 is_sl_item
    for is_sl_item in "$@"; do
        ((is_sl_i++))
        echo "$is_sl_i) $is_sl_item"
    done
}
is_test() {
    case $1 in
    number)
        [[ $2 =~ ^[1-9][0-9]*$ ]] && echo "$2"
        ;;
    port)
        [[ $2 =~ ^[1-9][0-9]*$ ]] && ((10#$2 <= 65535)) && echo ok
        ;;
    port_used)
        [[ $(is_port_used "$2") ]] && echo ok
        ;;
    domain)
        [[ $2 =~ ^[A-Za-z0-9_]([A-Za-z0-9_.-])*\.[A-Za-z0-9_]+$ ]] && echo "$2"
        ;;
    path)
        # 允许 /a、/ws/、/ 这类短路径与尾斜杠, 不允许 //、空格、?、#
        [[ $2 =~ ^/([A-Za-z0-9_.-]+/)*[A-Za-z0-9_.-]*$ && $2 != *"/../"* && $2 != */.. ]] && echo "$2"
        ;;
    uuid)
        [[ $2 =~ ^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$ ]] && echo "$2"
        ;;
    esac
}
is_port_used() {
    # 直接看 /proc/net/* 的监听套接字: 不依赖 ss/netstat (缺失时旧逻辑把警告文字
    # 当成占用结果, 所有端口都判占用), 也不缓存 (缓存会让第二次添加拿到旧占用表).
    # TCP 状态 0A=LISTEN, UDP 状态 07=已绑定未连接.
    # 服务停着时监听表里没有已有节点, 还要查 conf 目录已有配置占用的 listen_port,
    # 否则能写出重复端口配置, 服务一启动就冲突. 改端口/更改时 is_port_exclude
    # 是自己那个配置文件名, 排除它, 否则自己的旧端口永远判占用.
    local is_pu_hex is_pu_file
    [[ $1 =~ ^[0-9]+$ ]] || return
    # 已有 Caddy 配置时其 http/https 端口保留: Caddy 停着时监听表里没有,
    # 新节点占了 80/443, Caddy 再启动就冲突.
    if [[ $is_caddy || ( $is_caddyfile && -f $is_caddyfile ) ]]; then
        if [[ $1 == "$is_default_http_port" || $1 == "$is_default_https_port" ]]; then
            echo "$1"
            return
        fi
    fi
    printf -v is_pu_hex '%04X' "$1" 2>/dev/null || return
    for is_pu_file in /proc/net/tcp /proc/net/tcp6; do
        [[ -r $is_pu_file ]] || continue
        awk -v p="$is_pu_hex" '$4=="0A" {split($2,a,":"); if (a[2]==p) f=1} END{exit !f}' "$is_pu_file" && { echo "$1"; return; }
    done
    for is_pu_file in /proc/net/udp /proc/net/udp6; do
        [[ -r $is_pu_file ]] || continue
        awk -v p="$is_pu_hex" '$4=="07" {split($2,a,":"); if (a[2]==p) f=1} END{exit !f}' "$is_pu_file" && { echo "$1"; return; }
    done
    [[ $is_conf_dir && -d $is_conf_dir ]] || return
    for is_pu_file in "$is_conf_dir"/*.json; do
        [[ -f $is_pu_file ]] || continue
        case ${is_pu_file##*/} in *dynamic-port-*-link*) continue ;; esac
        [[ $is_port_exclude && ${is_pu_file##*/} == "$is_port_exclude" ]] && continue
        if jq -e --argjson p "$1" '[.inbounds[]?.listen_port] | index($p)' "$is_pu_file" >/dev/null 2>&1; then
            echo "$1"
            return
        fi
    done
}
# 节点引用默认自签证书时, 写配置前确保证书真的存在: init 里生成失败被忽略的话,
# 这里再生成一次并检查结果, 生成不了就报错不写连不上的节点.
# 引用其他证书路径 (Caddy 受信任证书/用户自备) 时不干预.
ensure_default_tls_cert() {
    [[ $is_tls_key == "$is_default_tls_key" && $is_tls_cer == "$is_default_tls_cer" ]] || return 0
    # 传了候选配置时只在它真的引用默认证书时才管 (Reality/SS 等不引用, 不拦)
    if [[ $1 ]]; then
        jq -e --arg k "$is_default_tls_key" '[.. | objects | .key_path // empty] | index($k)' <<<"$1" >/dev/null 2>&1 || return 0
    fi
    [[ -f $is_tls_key && -f $is_tls_cer ]] && return 0
    if [[ $(type -t ensure_tls_cert) == 'function' ]]; then
        ensure_tls_cert
    fi
    [[ -f $is_tls_key && -f $is_tls_cer ]] && return 0
    warn "自签证书生成失败 ($is_tls_cer / $is_tls_key 不存在), 节点无法启动, 原配置未改动."
    return 1
}
ask() {
    case $1 in
    set_ss_method)
        is_tmp_list=(${ss_method_list[@]})
        is_default_arg=$is_random_ss_method
        is_opt_msg="\n请选择加密方式:\n"
        is_opt_input_msg="(默认\e[92m $is_default_arg\e[0m):"
        is_ask_set=ss_method
        ;;
    set_protocol)
        is_tmp_list=(${protocol_list[@]})
        [[ $is_no_auto_tls ]] && {
            unset is_tmp_list
            for v in ${protocol_list[@]}; do
                [[ ${v,,} == 'shadowtls' ]] && continue
                [[ $(grep -i tls$ <<<$v) ]] && is_tmp_list=(${is_tmp_list[@]} $v)
            done
        }
        is_opt_msg="\n请选择协议:\n"
        is_ask_set=is_new_protocol
        ;;
    set_change_list)
        is_tmp_list=()
        for v in ${is_can_change[@]}; do
            is_tmp_list+=("${change_list[$v]}")
        done
        is_opt_msg="\n请选择更改:\n"
        is_ask_set=is_change_str
        is_opt_input_msg=$3
        ;;
    string)
        is_ask_set=$2
        is_opt_input_msg=$3
        ;;
    list)
        is_ask_set=$2
        [[ ! $is_tmp_list ]] && is_tmp_list=($3)
        is_opt_msg=$4
        is_opt_input_msg=$5
        ;;
    get_config_file)
        is_tmp_list=("${is_all_json[@]}")
        is_opt_msg="\n请选择配置:\n"
        is_ask_set=is_config_file
        ;;
    mainmenu)
        is_tmp_list=("${mainmenu[@]}")
        is_ask_set=is_main_pick
        is_emtpy_exit=1
        ;;
    esac
    msg $is_opt_msg
    [[ ! $is_opt_input_msg ]] && is_opt_input_msg="请选择 [\e[91m1-${#is_tmp_list[@]}\e[0m]:"
    [[ $is_tmp_list ]] && show_list "${is_tmp_list[@]}"
    # 子菜单可返回: 调用方设 is_allow_back=1, 输入 0 或直接回车返回 (REPLY=0)
    # 删除类列表 (卸载): 调用方设 is_del_default=1, 回车默认选第 1 项删除,
    # 输入 n 或其他取消 (REPLY=0), 不再循环重问.
    if [[ $is_del_default && $is_tmp_list ]]; then
        echo "n) 取消"
    elif [[ $is_allow_back && $is_tmp_list ]]; then
        echo "0) 返回"
    fi
    while :; do
        echo -ne $is_opt_input_msg
        # EOF (非 tty/管道结束) 直接退出, 否则空输入死循环刷屏;
        # 最后一行没换行时 read 返回失败但 REPLY 有值, 先处理这一行.
        IFS= read -r REPLY || [[ $REPLY ]] || {
            echo
            # 删除类列表 EOF 按取消处理, 回到调用方, 不直接退出脚本
            [[ $is_del_default ]] && REPLY=n || exit 1
        }
        is_reply_raw=$REPLY
        REPLY=${REPLY#"${REPLY%%[![:space:]]*}"}
        REPLY=${REPLY%"${REPLY##*[![:space:]]}"}
        [[ ! $REPLY && $is_emtpy_exit ]] && exit
        if [[ $is_del_default && $is_tmp_list ]]; then
            case $REPLY in
            '')
                REPLY=1
                printf -v "$is_ask_set" '%s' "${is_tmp_list[0]}"
                break
                ;;
            1 | 2)
                [[ $REPLY -le ${#is_tmp_list[@]} ]] && printf -v "$is_ask_set" '%s' "${is_tmp_list[$REPLY - 1]}" && break
                REPLY=0
                printf -v "$is_ask_set" '%s' ''
                msg "已取消."
                break
                ;;
            *)
                REPLY=0
                printf -v "$is_ask_set" '%s' ''
                msg "已取消."
                break
                ;;
            esac
        fi
        if [[ $is_allow_back && $is_tmp_list && ( ! $REPLY || $REPLY == '0' ) ]]; then
            REPLY=0
            printf -v "$is_ask_set" '%s' ''
            break
        fi
        [[ ! $REPLY && $is_default_arg ]] && printf -v "$is_ask_set" '%s' "$is_default_arg" && break
        [[ "$REPLY" == "${is_str}2${is_get}3${is_opt}3" && $is_ask_set == 'is_main_pick' ]] && {
            msg "\n${is_get}2${is_str}3${is_msg}3b${is_tmp}o${is_opt}y\n" && exit
        }
        if [[ ! $is_tmp_list ]]; then
            [[ $(grep port <<<$is_ask_set) ]] && {
                [[ ! $(is_test port "$REPLY") ]] && {
                    msg "$is_err 请输入正确的端口, 可选(1-65535)"
                    continue
                }
                # 更改时输入自己现在的端口不算占用 (监听表和已有配置里都是自己);
                # host 节点改 Caddy https 端口时 443 被 Caddy 监听也不算占用
                if [[ $(is_test port_used $REPLY) && $is_ask_set != 'door_port' ]] && ! [[ $is_change && $REPLY == "$port" ]] && ! [[ $is_ask_set == 'is_new_port' && $REPLY == "$is_default_https_port" && $is_caddy && $host ]]; then
                    msg "$is_err 无法使用 ($REPLY) 端口."
                    continue
                fi
            }
            [[ $(grep path <<<$is_ask_set) && ! $(is_test path "$REPLY") ]] && {
                [[ ! $tmp_uuid ]] && get_uuid
                msg "$is_err 请输入正确的路径, 例如: /$tmp_uuid"
                continue
            }
            [[ $(grep uuid <<<$is_ask_set) && ! $(is_test uuid "$REPLY") ]] && {
                [[ ! $tmp_uuid ]] && get_uuid
                msg "$is_err 请输入正确的 UUID, 例如: $tmp_uuid"
                continue
            }
            [[ $(grep ^y$ <<<$is_ask_set) ]] && {
                [[ $(grep -i ^y$ <<<"$REPLY") ]] && break
                msg "请输入 (y)"
                continue
            }
            if [[ $REPLY ]]; then
                # 密码类输入保留首尾空格原样, 其余用去空格后的值; 不用 export (带空格会被拆词截断, 还会进子进程环境)
                is_ask_value=$REPLY
                [[ $is_ask_set == *pass* || $is_ask_set == *psk* ]] && is_ask_value=$is_reply_raw
                printf -v "$is_ask_set" '%s' "$is_ask_value"
                msg "使用: ${!is_ask_set}"
                break
            fi
        else
            [[ $(is_test number "$REPLY") ]] && is_ask_result=${is_tmp_list[$REPLY - 1]}
            [[ $is_ask_result ]] && printf -v "$is_ask_set" '%s' "$is_ask_result" && msg "选择: ${!is_ask_set}" && break
        fi
        msg "输入${is_err}"
    done
    unset is_opt_msg is_opt_input_msg is_tmp_list is_ask_result is_default_arg is_emtpy_exit is_reply_raw is_ask_value is_allow_back is_del_default
}
create() {
    local is_create_snapshot= is_create_had_file=
    case $1 in
    server)
        check_protocol_version "$2" || return 1
        get new
        # host 会拼进文件名, 必须先验域名格式, 拒绝 / .. 空格等写到 conf 目录外
        if [[ $host ]] && ! is_valid_host "$host"; then
            err "域名格式不正确: $host"
            return 1
        fi
        is_listen_val=$is_listen_addr
        if [[ $host ]]; then
            is_config_name=$2-${host}.json
            [[ ! $(grep -E '^(trojan|hysteria2|tuic|anytls|naive|snell|shadowtls)$' <<<${2,,}) && ! $(grep -i quic <<<${2,,}) ]] && is_listen_val='127.0.0.1'
        else
            is_config_name=$2-${port}.json
        fi
        is_json_file=$is_conf_dir/$is_config_name
        [[ $is_change || ! $json_str ]] && get protocol "$2"
        is_add_out='{}'
        [[ $net == "reality" ]] && is_add_out=$(jq -n --arg v "public_key_$is_public_key" '{outbounds:[{type:"direct"},{tag:$v,type:"direct"}]}')
        is_new_json=$(jq -n --arg tag "$is_config_name" --arg type "$is_protocol" --arg listen "$is_listen_val" --argjson port "$port" --argjson out "$is_add_out" "{inbounds:[{tag:\$tag,type:\$type,listen:\$listen,listen_port:\$port,$json_str}]} + \$out")
        [[ $? != 0 || ! $is_new_json ]] && { err "生成配置失败, 原配置未改动."; return 1; }
        # ShadowTLS 单独一个入站无法代理, 必须 detour 到内层入站:
        # 自动补一个只听 127.0.0.1 的 Shadowsocks 内层入站 (凭据在 fix/更改时从旧文件保留).
        # 用户手动配了 detour 指向别处 (无内层入站) 时不补, 保留手动 detour.
        if [[ $is_protocol == 'shadowtls' ]] && [[ ! $is_stls_detour || $is_stls_inner_port ]]; then
            [[ ! $is_stls_inner_method ]] && is_stls_inner_method=chacha20-ietf-poly1305
            [[ ! $is_stls_inner_password ]] && get_uuid && is_stls_inner_password=$tmp_uuid
            [[ ! $is_stls_inner_port ]] && get_port && is_stls_inner_port=$tmp_port
            is_new_json=$(jq --arg tag "$is_config_name-ss" --argjson iport "$is_stls_inner_port" --arg method "$is_stls_inner_method" --arg pass "$is_stls_inner_password" '.inbounds[0].detour=$tag | .inbounds += [{tag:$tag,type:"shadowsocks",listen:"127.0.0.1",listen_port:$iport,network:"tcp",method:$method,password:$pass}]' <<<"$is_new_json")
            [[ $? != 0 || ! $is_new_json ]] && { err "生成 ShadowTLS 内层配置失败, 原配置未改动."; return 1; }
        fi
        # fix/更改时保留已有中转 (relay 出站 + route), 不再静默剥掉; 入站 tag 变了同步改 route 引用.
        if [[ $is_change && $is_config_file && -f $is_conf_dir/$is_config_file ]] && jq -e '[.outbounds[]? | select((.tag // "") | startswith("relay-"))] | length > 0' "$is_conf_dir/$is_config_file" >/dev/null 2>&1; then
            is_new_json=$(jq --arg oldtag "$is_config_file" --arg newtag "$is_config_name" --slurpfile old "$is_conf_dir/$is_config_file" '($old[0]) as $o | .outbounds = ((.outbounds // []) + [$o.outbounds[]? | select((.tag // "") | startswith("relay-"))]) | if ([.outbounds[].tag] | index("direct")) then . else .outbounds += [{tag:"direct",type:"direct"}] end | .route = ($o.route // {final:"direct",rules:[]}) | .route.rules = [(.route.rules // [])[] | if .inbound then .inbound = [.inbound[] | if . == $oldtag then $newtag else . end] else . end]' <<<"$is_new_json")
            [[ $? != 0 || ! $is_new_json ]] && { err "保留中转配置失败, 原配置未改动."; return 1; }
        fi
        [[ $is_test_json ]] && return
        [[ $is_gen ]] && {
            msg
            jq <<<$is_new_json
            msg
            return
        }
        # 同名配置不静默覆盖: 新建撞名 (如重复 add 同域名 TLS 节点) 直接拒绝,
        # 旧凭据不被冲掉; 更改改名撞到别的已有节点也拒绝. 更改自己同名正常覆盖.
        if [[ -f $is_json_file ]] && ! [[ $is_change && $is_config_file == "$is_config_name" ]]; then
            err "同名配置 ($is_config_name) 已存在, 拒绝覆盖. 如需修改请用更改/fix, 如需重建请先删除旧配置."
            return 1
        fi
        ensure_default_tls_cert "$is_new_json" || return 1
        # 写前快照: 后面 Caddy 站点创建失败时回滚 (新文件删除/覆盖文件恢复),
        # 改名时旧节点文件等 Caddy 成功后才删, 失败不留半成品也不丢旧节点.
        if [[ -f $is_json_file ]]; then
            is_create_snapshot=$(mktemp "$is_conf_dir/.tmp.XXXXXXXX") && cp -p "$is_json_file" "$is_create_snapshot" && is_create_had_file=1 || {
                [[ $is_create_snapshot ]] && rm -f "$is_create_snapshot"
                err "备份原配置失败, 原配置未改动."
                return 1
            }
        fi
        write_json_file "$is_json_file" "$is_new_json" || {
            [[ $is_create_snapshot ]] && rm -f "$is_create_snapshot"
            err "写入配置失败, 原配置未改动."
            return 1
        }
        unset is_conf_dir_empty
        if [[ $is_new_install ]]; then
            create config.json
        fi
        if [[ $is_caddy && $host && ! $is_no_auto_tls ]]; then
            if [[ $(grep -i quic <<<$net) ]]; then

                warn "QUIC 传输无法由 Caddy 终结 TLS, 已跳过 Caddy, 节点自带(自签)证书公网监听; 客户端需跳过证书校验."
            elif ! create caddy "$net"; then
                if [[ $is_create_had_file ]]; then
                    cp -f "$is_create_snapshot" "$is_json_file" && chmod 600 "$is_json_file"
                else
                    rm -f "$is_json_file"
                fi
                [[ $is_create_snapshot ]] && rm -f "$is_create_snapshot"
                warn "Caddy 站点创建失败, 已回滚节点配置, 原配置未改动."
                return 1
            fi
        fi
        [[ $is_create_snapshot ]] && rm -f "$is_create_snapshot"
        if [[ $is_change && $is_config_file && $is_config_file != $is_config_name ]]; then
            is_no_del_msg=1
            del "$is_config_file" || warn "新配置已写入, 但旧配置删除失败: $is_config_file, 请手动删除."
            # del 删了旧域名站点后 Caddy 还在跑旧站点, 再重启一次加载新状态
            [[ $is_del_host && ! $is_no_restart ]] && manage restart caddy
        fi
        # is_no_restart 不是失败, 不能让末尾条件测试的假值冒充 create 失败
        if [[ ! $is_no_restart ]]; then
            manage restart
            return $?
        fi
        return 0
        ;;
    client)
        is_client=1
        get info "$2"
        get client-json
        [[ ! $is_client_id_json ]] && { err "($is_config_name) 不支持生成客户端配置."; return 1; }
        # 带完整 dns+route: 出站的 domain_resolver=local 有对应服务器, 单独合并出站时也要一并带上
        is_new_json=$(jq -n --arg tag "$is_config_name" --argjson ob "$is_client_id_json" '{dns:{servers:[{type:"local",tag:"local"}],final:"local"},route:{default_domain_resolver:"local"},outbounds: [($ob | if type == "array" then .[] else .tag = $tag end)]}')
        [[ $? != 0 || ! $is_new_json ]] && { err "生成客户端配置失败."; return 1; }
        msg "
------------- $is_config_name & 客户端配置 (AiMi) -------------"
        msg
        jq <<<$is_new_json
        msg
        ;;
    caddy)
        load caddy.sh
        if [[ $is_install_caddy ]]; then
            caddy_config new || return 1
        fi
        [[ ! -d $is_caddy_conf ]] && { mkdir -p "$is_caddy_conf" || return 1; }
        [[ ! $(grep -F "$is_caddy_conf" "$is_caddyfile" 2>/dev/null) ]] && {
            msg "import $is_caddy_conf/*.conf" >>"$is_caddyfile" || return 1
        }
        caddy_config "$2" || return 1
        # 重启失败不算站点创建失败 (站点已校验通过), manage 自己会报失败
        [[ ! $is_no_restart ]] && manage restart caddy
        return 0
        ;;
    config.json)
        refresh_core_version
        is_log='log:{output:"/var/log/'$is_core'/access.log",level:"info","timestamp":true}'
        is_dns_route=
        if [[ $is_new_dns ]]; then
            is_dns='dns:{servers:[{type:"local",tag:"local",prefer_go:true}]}'
            is_dns_route='route:{default_domain_resolver:"local"},'
        else
            # 旧核心或版本读不到: dns:{} 两边都合法, 不猜新格式写坏
            is_dns='dns:{}'
        fi
        is_ntp='ntp:{"enabled":true,"server":"time.apple.com"},'
        [[ ! -f $is_config_json && ! $is_ntp_on ]] && is_ntp=
        is_outbounds='outbounds:[{tag:"direct",type:"direct"}]'
        is_server_config_json=$(jq "{$is_log,$is_dns,$is_ntp${is_dns_route}$is_outbounds}" <<<{})
        [[ $? != 0 || ! $is_server_config_json ]] && { err "生成 config.json 失败, 原配置未改动."; return 1; }
        # 重生成时保留用户已有的 dns/route/ntp/outbounds (dns 非空才保留: 旧版 dns:{}
        # 要升级成新默认). ntp 整段保留, 自定义 server/开关不被重置.
        if [[ -f $is_config_json ]] && jq -e . "$is_config_json" >/dev/null 2>&1; then
            is_server_config_json=$(jq --argjson new "$is_server_config_json" '. as $o | $new | if (($o.dns // {}) | length > 0) then .dns = $o.dns else . end | if (($o.route // {}) | length > 0) then .route = $o.route elif (($o.dns // {}) | length > 0) and (([$o.dns.servers[]?.tag] | index("local")) | not) then del(.route) else . end | if ($o | has("ntp")) then .ntp = $o.ntp else . end | if (($o.outbounds // []) | length > 0) then .outbounds = $o.outbounds else . end' "$is_config_json")
            [[ $? != 0 || ! $is_server_config_json ]] && { err "合并已有 dns/route 失败, 原配置未改动."; return 1; }
        fi
        # 新核心下把保留下来的旧格式 DNS 迁到新格式, 并修复悬空 tag
        if [[ $is_new_dns ]]; then
            is_migrated_json=$(migrate_legacy_dns_json "$is_server_config_json") || {
                err "旧格式 DNS 无法自动迁移, 原配置未改动, 请手动按 sing-box 新格式改 $is_config_json 的 dns.servers."
                return 1
            }
            is_server_config_json=$is_migrated_json
        fi
        write_json_file "$is_config_json" "$is_server_config_json" || { err "写入 config.json 失败, 原配置未改动."; return 1; }
        if [[ ! $is_no_restart ]]; then
            manage restart
            return $?
        fi
        return 0
        ;;
    esac
}
change() {
    is_change=1
    is_dont_show_info=1
    # auto/新协议标志每轮重新判定, 不能沿用上一次更改的
    unset is_auto is_set_new_protocol
    if [[ $2 ]]; then
        case ${2,,} in
        full)
            is_change_id=full
            ;;
        new)
            is_change_id=0
            ;;
        port)
            is_change_id=1
            ;;
        host)
            is_change_id=2
            ;;
        path)
            is_change_id=3
            ;;
        pass | passwd | password)
            is_change_id=4
            ;;
        id | uuid)
            is_change_id=5
            ;;
        ssm | method | ss-method | ss_method)
            is_change_id=6
            ;;
        dda | door-addr | door_addr)
            is_change_id=7
            ;;
        ddp | door-port | door_port)
            is_change_id=8
            ;;
        key | publickey | privatekey)
            is_change_id=9
            ;;
        sni | servername | servernames)
            is_change_id=10
            ;;
        web | proxy-site)
            is_change_id=11
            ;;
        user | username)
            is_change_id=12
            ;;
        *)
            [[ $is_try_change ]] && { unset is_change is_dont_show_info; return; }
            err "无法识别 ($2) 更改类型."
            ;;
        esac
    fi
    [[ $is_try_change ]] && { unset is_change is_dont_show_info; return; }
    # full/new 的参数由 add 校验个数, key 用到 $4, 其余更改类型多余参数警告
    if [[ $4 && $is_change_id != 'full' && $is_change_id != '0' && $is_change_id != '9' ]]; then
        warn "多余参数已忽略: ${*:4}"
    fi
    [[ $is_dont_auto_exit ]] && {
        get info "$1"
    } || {
        [[ $is_change_id ]] && {
            is_change_msg=${change_list[$is_change_id]}
            [[ $is_change_id == 'full' ]] && {
                [[ $3 ]] && is_change_msg="更改多个参数" || is_change_msg=
            }
            [[ $is_change_msg ]] && _green "\n快速执行: $is_change_msg"
        }
        info "$1"
        [[ $is_auto_get_config ]] && msg "\n自动选择: $is_config_file"
    }
    is_old_net=$net
    # 改名前先记住旧域名: 改名删旧文件时靠它删旧 Caddy 配置 (full 改域名也要)
    old_host=$host
    # 端口检查排除自己这个文件, 否则自己的旧端口判占用
    is_port_exclude=$is_config_file
    [[ $is_tcp_http ]] && net=http
    [[ $host ]] && net=$is_protocol-$net-tls
    [[ $is_reality && $net_type =~ 'http' ]] && net=rh2
    [[ $3 == 'auto' ]] && is_auto=1
    is_dont_show_info=
    [[ ! $is_change_id ]] && {
        ask set_change_list
        is_change_id=${is_can_change[$REPLY - 1]}
    }
    case $is_change_id in
    full)
        add "$net" "${@:3}"
        ;;
    0)
        is_set_new_protocol=1
        add "${@:3}"
        ;;
    1)
        is_new_port=$3
        [[ $host && ! $is_caddy ]] && err "($is_config_file) 不支持更改端口, 因为没啥意义."
        if [[ $is_new_port && ! $is_auto ]]; then
            must_test port "$is_new_port" "请输入正确的端口, 可选(1-65535)"
            # 443 例外: host 节点改的是 Caddy https 端口, 443 本来就被 Caddy 监听;
            # 非 host 节点改回自己现在的端口也不算占用. 其余情况查监听+已有配置.
            if [[ $(is_test port_used $is_new_port) ]] && ! [[ $is_new_port == "$is_default_https_port" && $is_caddy && $host ]] && ! [[ ! $host && $is_new_port == "$port" ]]; then
                err "无法使用 ($is_new_port) 端口"
            fi
        fi
        [[ $is_auto ]] && get_port && is_new_port=$tmp_port
        [[ ! $is_new_port ]] && ask string is_new_port "请输入新端口:"
        if [[ $is_caddy && $host ]]; then
            net=$is_old_net
            is_https_port=$is_new_port
            load caddy.sh
            caddy_config "$net"
            manage restart caddy
            info
        else
            add "$net" "$is_new_port"
        fi
        ;;
    2)
        is_new_host=$3
        [[ ! $host ]] && err "($is_config_file) 不支持更改域名."
        [[ ! $is_new_host ]] && ask string is_new_host "请输入新域名:"
        is_new_host=${is_new_host,,}
        is_valid_host "$is_new_host" || err "域名格式不正确: $is_new_host"
        old_host=$host
        add "$net" "$is_new_host"
        ;;
    3)
        is_new_path=$3
        [[ ! $path ]] && err "($is_config_file) 不支持更改路径."
        [[ $is_auto ]] && get_uuid && is_new_path=/$tmp_uuid
        [[ ! $is_new_path ]] && ask string is_new_path "请输入新路径:"
        add "$net" auto auto "$is_new_path"
        ;;
    4)
        is_new_pass=$3
        if [[ $ss_password || $password ]]; then
            [[ $is_auto ]] && {
                get_uuid && is_new_pass=$tmp_uuid
                [[ $ss_password ]] && is_new_pass=$(get ss2022 "$ss_method")
            }
        else
            err "($is_config_file) 不支持更改密码."
        fi
        [[ ! $is_new_pass ]] && ask string is_new_pass "请输入新密码:"
        password=$is_new_pass
        ss_password=$is_new_pass
        is_socks_pass=$is_new_pass
        add "$net"
        ;;
    5)
        is_new_uuid=$3
        [[ ! $uuid ]] && err "($is_config_file) 不支持更改 UUID."
        [[ $is_auto ]] && get_uuid && is_new_uuid=$tmp_uuid
        [[ ! $is_new_uuid ]] && ask string is_new_uuid "请输入新 UUID:"
        add "$net" auto "$is_new_uuid"
        ;;
    6)
        is_new_method=$3
        [[ $net != 'ss' ]] && err "($is_config_file) 不支持更改加密方式."
        [[ $is_auto ]] && is_new_method=$is_random_ss_method
        [[ ! $is_new_method ]] && {
            ask set_ss_method
            is_new_method=$ss_method
        }
        add "$net" auto auto "$is_new_method"
        ;;
    7)
        is_new_door_addr=$3
        [[ $net != 'direct' ]] && err "($is_config_file) 不支持更改目标地址."
        [[ ! $is_new_door_addr ]] && ask string is_new_door_addr "请输入新的目标地址:"
        is_valid_addr "$is_new_door_addr" || err "目标地址格式不正确: $is_new_door_addr"
        door_addr=$is_new_door_addr
        add "$net"
        ;;
    8)
        is_new_door_port=$3
        [[ $net != 'direct' ]] && err "($is_config_file) 不支持更改目标端口."
        [[ ! $is_new_door_port ]] && {
            ask string door_port "请输入新的目标端口:"
            is_new_door_port=$door_port
        }
        add "$net" auto auto "$is_new_door_port"
        ;;
    9)
        is_new_private_key=$3
        is_new_public_key=$4
        [[ ! $is_reality ]] && err "($is_config_file) 不支持更改密钥."
        if [[ $is_auto ]]; then
            get_pbk
            add "$net"
        else
            [[ $is_new_private_key && ! $is_new_public_key ]] && {
                err "无法找到 Public key."
            }
            [[ ! $is_new_private_key ]] && ask string is_new_private_key "请输入新 Private key:"
            [[ ! $is_new_public_key ]] && ask string is_new_public_key "请输入新 Public key:"
            if [[ $is_new_private_key == $is_new_public_key ]]; then
                err "Private key 和 Public key 不能一样."
            fi
            # Reality 密钥是 32 字节 base64url (43 字符), 先验格式
            [[ $is_new_private_key =~ ^[A-Za-z0-9_-]{43}=?$ ]] || err "Private key 格式不正确."
            [[ $is_new_public_key =~ ^[A-Za-z0-9_-]{43}=?$ ]] || err "Public key 格式不正确."
            # 把新密钥写进临时副本并校验改后的配置, 不过不落盘
            [[ $(jq -r '.inbounds[0].tls.reality.private_key // empty' "$is_conf_dir/$is_config_file") ]] || err "原配置里找不到 Reality Private key, 原配置未改动."
            is_tmp_json=$(mktemp)
            # 公钥存在 tag 为 public_key_* 的出站里, 位置不固定 (加中转后顺序会变),
            # 按前缀找; 没有就补一个, 不能假设是 outbounds[1] (那可能是 direct)
            if ! jq --arg priv "$is_new_private_key" --arg pubtag "public_key_$is_new_public_key" \
                '.inbounds[0].tls.reality.private_key = $priv
                 | if ([.outbounds[]?.tag | select((. // "") | startswith("public_key_"))] | length) > 0
                   then .outbounds |= map(if ((.tag // "") | startswith("public_key_")) then .tag = $pubtag else . end)
                   else .outbounds = ((.outbounds // []) + [{tag:$pubtag,type:"direct"}]) end' \
                "$is_conf_dir/$is_config_file" >$is_tmp_json; then
                rm -f $is_tmp_json
                err "生成临时配置失败, 原配置未改动."
            fi
            if [[ $(jq -r '.inbounds[0].tls.reality.private_key // empty' $is_tmp_json) != "$is_new_private_key" ]]; then
                rm -f $is_tmp_json
                err "原配置里找不到 Reality Private key, 原配置未改动."
            fi
            if ! $is_core_bin check -c $is_tmp_json &>/dev/null; then
                rm -f $is_tmp_json
                err "新密钥无法通过测试, 原配置未改动."
            fi
            rm -f $is_tmp_json
            is_private_key=$is_new_private_key
            is_public_key=$is_new_public_key
            is_test_json=
            add "$net"
        fi
        ;;
    10)
        is_new_servername=$3
        [[ ! $is_reality ]] && err "($is_config_file) 不支持更改 serverName."
        [[ $is_auto ]] && is_new_servername=$is_random_servername
        [[ ! $is_new_servername ]] && ask string is_new_servername "请输入新的 serverName:"
        is_new_servername=${is_new_servername,,}
        is_valid_host "$is_new_servername" || err "serverName 格式不正确: $is_new_servername"
        is_servername=$is_new_servername
        [[ $(grep -i "^github.com$" <<<$is_servername) ]] && {
            err "墙啦"
        }
        add "$net"
        ;;
    11)
        is_new_proxy_site=$3
        [[ ! $is_caddy && ! $host ]] && {
            err "($is_config_file) 不支持更改伪装网站."
        }
        [[ ! -f $is_caddy_conf/${host}.conf.add ]] && err "无法配置伪装网站."
        [[ ! $is_new_proxy_site ]] && ask string is_new_proxy_site "请输入新的伪装网站 (例如 example.com):"
        proxy_site=$(sed 's#^.*//##;s#/$##' <<<"$is_new_proxy_site")
        proxy_site=${proxy_site,,}
        is_valid_host "$proxy_site" || err "伪装网站域名格式不正确: $proxy_site"
        [[ $(grep -i "^github.com$" <<<$proxy_site) ]] && {
            err "墙啦"
        } || {
            load caddy.sh
            caddy_config proxy || err "伪装网站配置失败, 原配置未改动."
            manage restart caddy
        }
        msg "\n已更新伪装网站为: $(_green $proxy_site) \n"
        ;;
    12)
        [[ ! $is_socks_user ]] && err "($is_config_file) 不支持更改用户名 (Username)."
        [[ $3 ]] && is_socks_user=$3 || ask string is_socks_user "请输入新用户名 (Username):"
        add "$net"
        ;;
    esac
    unset is_change is_change_id is_auto is_set_new_protocol is_old_net
}
del() {
    # 返回 0 只代表真的删掉了; 找不到/匹配多个/删不掉都报错返回 1 (ddel 靠它判失败,
    # 不能静默成功). 菜单删除忽略返回值, err 在菜单子shell里退出回菜单.
    unset is_del_host
    [[ $is_conf_dir_empty && $(ls "$is_conf_dir" 2>/dev/null | grep '\.json$') ]] && unset is_conf_dir_empty
    if [[ $is_conf_dir_empty ]]; then
        warn "当前配置目录为空, 没有可删除的配置."
        return 1
    fi
    is_dont_get_ip=1
    [[ ! $is_config_file ]] && get info "$1"
    if [[ ! $is_config_file ]]; then
        # get file 已对找不到报错; 匹配多个时它不报错, 这里补上, 避免以为删成功了
        [[ ${#is_all_json[@]} -gt 1 ]] && warn "($1) 匹配到多个配置: ${is_all_json[*]}, 未删除, 请使用完整文件名."
        unset is_dont_get_ip
        return 1
    fi
    if [[ $is_main_start && ! $is_no_del_msg ]]; then
        msg "\n删除配置文件: $is_config_file"
        pause del || { unset is_dont_get_ip; return 1; }
    fi
    case $is_config_file in */*)
        err "配置文件名不正确: $is_config_file"
        unset is_dont_get_ip
        return 1
        ;;
    esac
    if [[ ! -f $is_conf_dir/$is_config_file ]]; then
        warn "配置文件不存在, 未删除: $is_config_file"
        unset is_dont_get_ip
        [[ $is_dont_auto_exit ]] && unset is_config_file
        return 1
    fi
    rm -f "$is_conf_dir/$is_config_file"
    if [[ -e $is_conf_dir/$is_config_file ]]; then
        warn "删除失败: $is_config_file"
        unset is_dont_get_ip
        return 1
    fi
    # 删节点连同该节点的 .bak 凭据备份一起删 (含 .bak.<时间戳> 及撞名时的 .<pid> 后缀);
    # 只认本节点文件名前缀, 不碰其他节点与 config.json 的备份. 更改改名删旧文件不是
    # 删节点, 旧备份留作回滚, 不删.
    if [[ ! $is_change ]]; then
        local is_del_bak
        rm -f "$is_conf_dir/$is_config_file.bak"
        for is_del_bak in "$is_conf_dir/$is_config_file.bak."[0-9]*; do
            [[ -e $is_del_bak ]] || continue
            [[ ${is_del_bak##*.bak.} =~ ^[0-9]{14}(\.[0-9]+)?$ ]] && rm -f "$is_del_bak"
        done
        [[ -e $is_conf_dir/$is_config_file.bak ]] && warn "节点已删除, 但其 .bak 备份删除失败: $is_config_file.bak"
    fi
    [[ ! $is_new_json && ! $is_no_restart ]] && manage restart
    [[ ! $is_no_del_msg ]] && _green "\n已删除: $is_config_file\n"
    if [[ $is_caddy ]]; then
        is_del_host=$host
        # 更改改名删旧文件: 删旧域名的 Caddy 配置; 旧域名未知时不删 (更不能删新域名的),
        # 也不能直接 return 跳过后面的状态清理
        [[ $is_change ]] && is_del_host=$old_host
        if [[ $is_del_host && $host != $old_host ]]; then
            rm -f "$is_caddy_conf/$is_del_host.conf" "$is_caddy_conf/$is_del_host.conf.add"
            [[ ! $is_new_json && ! $is_no_restart ]] && manage restart caddy
        else
            unset is_del_host
        fi
    fi
    if [[ ! $(ls "$is_conf_dir" 2>/dev/null | grep '\.json$') && ! $is_change ]]; then
        warn "当前配置目录为空! 因为你刚刚删除了最后一个配置文件."
        is_conf_dir_empty=1
    fi
    unset is_dont_get_ip
    [[ $is_dont_auto_exit ]] && unset is_config_file
    return 0
}
uninstall() {
    if [[ $is_caddy ]]; then
        is_tmp_list=("卸载 $is_core_name" "卸载 ${is_core_name} & Caddy")
        is_del_default=1
        ask list is_do_uninstall null "\n请选择卸载:\n" "回车删除，输入 2 连 Caddy 一起删除，输入 n 取消："
        [[ $REPLY == '0' ]] && return 1
    else
        msg "\n卸载 ${is_core_name}"
        pause del || return 1
    fi
    manage stop &>/dev/null
    manage disable &>/dev/null
    # $is_core_dir 内的 .backup.* 随目录一并删除; 命令链接与 unit 的 .bak 在目录外, 单独删.
    # /usr/bin/jq.bak 是系统原文件的备份, 不删.
    rm -rf $is_core_dir $is_log_dir $is_sh_bin ${is_sh_bin}.bak ${is_sh_bin/$is_sh_name/万物} ${is_sh_bin/$is_sh_name/万物}.bak /lib/systemd/system/$is_core.service /lib/systemd/system/$is_core.service.bak
    sed -i "/alias $is_sh_name=/d;/alias AiMi=/d" /root/.bashrc
    if [[ $REPLY == '2' ]]; then
        manage stop caddy &>/dev/null
        manage disable caddy &>/dev/null
        rm -rf $is_caddy_dir $is_caddy_data $is_caddy_bin /lib/systemd/system/caddy.service /lib/systemd/system/caddy.service.bak
    fi
    systemctl daemon-reload &>/dev/null
    [[ $is_install_sh ]] && return
    _green "\n卸载完成!"
    msg "脚本哪里需要完善? 请反馈"
    msg "反馈问题) $(msg_ul https://github.com/${is_sh_repo}/issues)\n"
}
manage() {
    [[ $is_dont_auto_exit ]] && return
    local is_do_rc is_wait_i
    is_run_fail=
    case $1 in
    1 | start)
        is_do=start
        is_do_msg=启动
        is_test_run=1
        ;;
    2 | stop)
        is_do=stop
        is_do_msg=停止
        is_test_run=
        ;;
    3 | r | restart)
        is_do=restart
        is_do_msg=重启
        is_test_run=1
        ;;
    *)
        is_do=$1
        is_do_msg=$1
        is_test_run=
        ;;
    esac
    case $2 in
    caddy)
        is_do_name=$2
        is_run_bin=$is_caddy_bin
        is_do_name_msg=Caddy
        ;;
    *)
        is_do_name=$is_core
        is_run_bin=$is_core_bin
        is_do_name_msg=$is_core_name
        ;;
    esac
    systemctl "$is_do" "$is_do_name"
    is_do_rc=$?
    # 首次安装时服务可能还没装好, 安装流程自己会验证, 这里不等待不误报
    [[ $is_new_install ]] && return $is_do_rc
    if [[ $is_do == 'stop' ]]; then
        for is_wait_i in 1 2 3 4 5 6 7 8 9 10; do
            is_service_running "$is_do_name" || return 0
            sleep 0.5
        done
        is_run_fail=${is_do_name_msg,,}
        [[ ! $is_no_manage_msg ]] && warn "(停止) $is_do_name_msg 失败, 进程仍在运行."
        return 1
    fi
    if [[ $is_test_run ]]; then
        # 等进程真正起来再报成功 (systemctl is-active 优先, 无 unit 时看进程名),
        # 起来后再等 1 秒复查, 避免配置错误秒退却报成功.
        for is_wait_i in 1 2 3 4 5 6 7 8 9 10; do
            is_service_running "$is_do_name" && break
            sleep 0.5
        done
        if is_service_running "$is_do_name"; then
            sleep 1
            is_service_running "$is_do_name" && return 0
        fi
        is_run_fail=${is_do_name_msg,,}
        [[ ! $is_no_manage_msg ]] && {
            msg
            warn "($is_do_msg) $is_do_name_msg 失败"
            _yellow "检测到运行失败, 自动执行测试运行."
            get test-run
            _yellow "测试结束, 请按 Enter 退出."
        }
        return 1
    fi
    return $is_do_rc
}
# 参数校验失败即退出：$1=is_test 类型 $2=待校验值 $3=错误信息
must_test() {
    [[ ! $(is_test "$1" "$2") ]] && err "$3"
}
# 在加密方式列表里按忽略大小写查找，$1=输入值，找到则输出规范写法
find_ss_method() {
    local is_fsm_v
    for is_fsm_v in "${ss_method_list[@]}"; do
        [[ "${is_fsm_v,,}" == "${1,,}" ]] && { echo "$is_fsm_v"; return 0; }
    done
    return 1
}
add() {
    # 新建配置：先清掉上一次操作（查看/删除/更改）留下的单节点状态，
    # 否则新建会沿用旧节点的协议/端口/UUID/密钥（例如选 hy2 却建成 vless）。
    # 更改流程（is_change=1）要沿用旧值，不清。
    # 注意：is_tls_key/is_tls_cer/is_https_port 是 init.sh 设的环境默认值（自签证书/443），不是单节点状态，不能 unset，只能恢复成默认值，否则自签 TLS 节点会因证书路径为空起不来。
    [[ ! $is_change ]] && reset_node_state
    # is_use_*/is_new_protocol 由本次参数重新判定: 沿用上次会串协议/域名/密码,
    # 无法识别的协议名也会被上次的值掩盖. 更改流程同样要重新判定.
    unset is_use_port is_use_uuid is_use_host is_use_path is_use_pass is_use_method is_use_door_addr is_use_door_port is_use_socks_user is_use_socks_pass is_use_servername is_use_snell_ver is_use_stls_ver is_use_handshake is_use_domain is_use_tls is_new_protocol is_add_opts is_err_tips is_lower
    is_lower=${1,,}
    if [[ $is_lower ]]; then
        case $is_lower in
        ws | tcp | quic | http)
            is_new_protocol=VMess-${is_lower^^}
            ;;
        wss | h2 | hu | vws | vh2 | vhu | tws | th2 | thu)
            is_new_protocol=$(sed -E "s/^V/VLESS-/;s/^T/Trojan-/;/^(W|H)/{s/^/VMess-/};s/WSS/WS/;s/HU/HTTPUpgrade/" <<<${is_lower^^})-TLS
            ;;
        r | reality)
            is_new_protocol=VLESS-REALITY
            ;;
        rh2)
            is_new_protocol=VLESS-HTTP2-REALITY
            ;;
        ss)
            is_new_protocol=Shadowsocks
            ;;
        door | direct)
            is_new_protocol=Direct
            ;;
        tuic)
            is_new_protocol=TUIC
            ;;
        hy | hy2 | hysteria*)
            is_new_protocol=Hysteria2
            ;;
        trojan)
            is_new_protocol=Trojan
            ;;
        socks)
            is_new_protocol=Socks
            ;;
        anytls | atls)
            is_new_protocol=AnyTLS
            ;;
        mixed | mix)
            is_new_protocol=Mixed
            ;;
        snell | sn)
            is_new_protocol=Snell
            ;;
        shadowtls | stls | st)
            is_new_protocol=ShadowTLS
            ;;
        naive | nv)
            is_new_protocol=Naive
            ;;
        *)
            for v in ${protocol_list[@]}; do
                [[ "${v,,}" == "$is_lower" ]] && is_new_protocol=$v && break
            done
            [[ ! $is_new_protocol ]] && err "无法识别 ($1), 请使用: $is_sh_name add [protocol] [args... | auto]"
            ;;
        esac
    fi
    [[ ! $is_new_protocol ]] && ask set_protocol
    check_protocol_version "$is_new_protocol" || return 1
    case ${is_new_protocol,,} in
    snell*)
        is_use_port=$2
        is_use_pass=$3
        is_use_snell_ver=$4
        is_add_opts="[port] [psk] [version]"
        ;;
    shadowtls*)
        is_use_port=$2
        is_use_pass=$3
        is_use_stls_ver=$4
        is_use_handshake=$5
        is_add_opts="[port] [password] [version] [handshake]"
        ;;
    naive*)
        is_use_port=$2
        is_use_socks_user=$3
        is_use_socks_pass=$4
        is_use_domain=$5
        is_add_opts="[port] [username] [password] [domain]"
        ;;
    *-tls)
        is_use_tls=1
        is_use_host=$2
        is_use_uuid=$3
        is_use_path=$4
        is_add_opts="[host] [uuid] [/path]"
        ;;
    vmess* | tuic*)
        is_use_port=$2
        is_use_uuid=$3
        [[ ${is_new_protocol,,} == 'tuic' ]] && is_use_domain=$4
        is_add_opts="[port] [uuid]"
        [[ ${is_new_protocol,,} == 'tuic' ]] && is_add_opts="[port] [uuid] [domain]"
        ;;
    trojan* | hysteria*)
        is_use_port=$2
        is_use_pass=$3
        is_use_domain=$4
        is_add_opts="[port] [password] [domain]"
        ;;
    *reality*)
        is_reality=1
        is_use_port=$2
        is_use_uuid=$3
        is_use_servername=$4
        is_add_opts="[port] [uuid] [sni]"
        ;;
    shadowsocks)
        is_use_port=$2
        is_use_pass=$3
        is_use_method=$4
        is_add_opts="[port] [password] [method]"
        ;;
    direct)
        is_use_port=$2
        is_use_door_addr=$3
        is_use_door_port=$4
        is_add_opts="[port] [remote_addr] [remote_port]"
        ;;
    socks)
        is_use_port=$2
        is_use_socks_user=$3
        is_use_socks_pass=$4
        is_add_opts="[port] [username] [password]"
        ;;
    anytls*)
        is_use_port=$2
        is_use_pass=$3
        is_use_domain=$4
        is_add_opts="[port] [password] [domain]"
        ;;
    mixed*)
        is_use_port=$2
        is_use_socks_user=$3
        is_use_socks_pass=$4
        is_add_opts="[port] [username] [password]"
        ;;
    esac
    # 多余参数直接报错: 多半是参数顺序写错, 静默忽略会建出与预期不同的节点
    is_add_opts_arr=($is_add_opts)
    if [[ $# -gt $((${#is_add_opts_arr[@]} + 1)) ]]; then
        err "参数过多, 请使用: $is_sh_name add ${1:-$is_new_protocol} $is_add_opts"
    fi
    unset is_add_opts_arr
    [[ $1 && ! $is_change ]] && {
        msg "\n使用协议: $is_new_protocol"
        is_err_tips="\n\n请使用: $(_green $is_sh_name add $1 $is_add_opts) 来添加 $is_new_protocol 配置"
    }
    if [[ $is_set_new_protocol ]]; then
        unset is_ver is_psk is_handshake
        case $is_old_net in
        h2 | ws | httpupgrade)
            old_host=$host
            [[ ! $is_use_tls ]] && host=
            ;;
        reality)
            net_type=
            [[ ! $(grep -i reality <<<$is_new_protocol) ]] && is_reality=
            ;;
        ss)
            [[ $(is_test uuid $ss_password) ]] && uuid=$ss_password
            ;;
        esac
        [[ ! $(is_test uuid $uuid) ]] && uuid=
        [[ $(is_test uuid $password) ]] && uuid=$password
    fi
    if [[ $is_no_auto_tls && ! $is_use_tls && ! $(grep -E '^(anytls|snell|shadowtls|naive)$' <<<${is_new_protocol,,}) ]]; then
        err "$is_new_protocol 不支持手动配置 tls."
    fi
    if [[ $2 ]]; then
        for v in is_use_port is_use_uuid is_use_host is_use_path is_use_pass is_use_method is_use_door_addr is_use_door_port is_use_socks_user is_use_socks_pass is_use_servername is_use_snell_ver is_use_stls_ver is_use_handshake is_use_domain; do
            [[ ${!v} == 'auto' ]] && unset $v
        done
        if [[ $is_use_port ]]; then
            must_test port "$is_use_port" "($is_use_port) 不是一个有效的端口. $is_err_tips"
            # 查监听+已有配置占用; 更改时传自己现在的端口不算占用
            if [[ $(is_test port_used $is_use_port) && ! $is_gen ]] && ! [[ $is_change && $is_use_port == "$port" ]]; then
                err "无法使用 ($is_use_port) 端口. $is_err_tips"
            fi
            port=$is_use_port
        fi
        if [[ $is_use_door_port ]]; then
            must_test port "$is_use_door_port" "(${is_use_door_port}) 不是一个有效的目标端口. $is_err_tips"
            door_port=$is_use_door_port
        fi
        if [[ $is_use_uuid ]]; then
            must_test uuid "$is_use_uuid" "($is_use_uuid) 不是一个有效的 UUID. $is_err_tips"
            uuid=$is_use_uuid
        fi
        if [[ $is_use_path ]]; then
            must_test path "$is_use_path" "($is_use_path) 不是有效的路径. $is_err_tips"
            path=$is_use_path
        fi
        if [[ $is_use_method ]]; then
            is_tmp_use_type=$(find_ss_method "$is_use_method")
            [[ ! ${is_tmp_use_type} ]] && {
                warn "(${is_use_method}) 不是一个可用的加密方式."
                msg "加密方式可用如下: "
                for v in "${ss_method_list[@]}"; do
                    msg "\t\t$v"
                done
                msg "$is_err_tips\n"
                exit 1
            }
            ss_method=$is_tmp_use_type
        fi
        [[ $is_use_pass ]] && ss_password=$is_use_pass && password=$is_use_pass
        [[ $is_use_host ]] && host=${is_use_host,,}
        if [[ $is_use_door_addr ]]; then
            is_valid_addr "$is_use_door_addr" || err "($is_use_door_addr) 不是一个有效的目标地址. $is_err_tips"
            door_addr=$is_use_door_addr
        fi
        if [[ $is_use_servername ]]; then
            is_use_servername=${is_use_servername,,}
            is_valid_host "$is_use_servername" || err "($is_use_servername) 不是一个有效的 SNI (serverName). $is_err_tips"
            is_servername=$is_use_servername
        fi
        [[ $is_use_socks_user ]] && is_socks_user=$is_use_socks_user
        [[ $is_use_socks_pass ]] && is_socks_pass=$is_use_socks_pass
        [[ $is_use_snell_ver ]] && is_ver=$is_use_snell_ver
        [[ $is_use_stls_ver ]] && is_ver=$is_use_stls_ver
        [[ $is_use_handshake ]] && is_handshake=$is_use_handshake


        [[ ${is_new_protocol,,} == 'snell' && $is_ver && ! $(grep -E -o '^[56]$' <<<"$is_ver") ]] && {
            err "($is_ver) 不是一个可用的 Snell 版本, 可选: 5 或 6. $is_err_tips"
        }
        [[ ${is_new_protocol,,} == 'shadowtls' && $is_ver && ! $(grep -E -o '^[123]$' <<<"$is_ver") ]] && {
            err "($is_ver) 不是一个可用的 ShadowTLS 版本, 可选: 1, 2 或 3. $is_err_tips"
        }
    fi
    # Naive 无域名会用自签名证书, 客户端连不上: 新建时必须给域名申请受信任证书
    # (更改/fix 已有节点不拦, gen 只打印配置不拦, no-auto-tls 明确警告自备证书).
    if [[ ${is_new_protocol,,} == 'naive' && ! $is_change && ! $is_gen && ! $is_use_domain && ! $is_cert_domain ]]; then
        if [[ $is_no_auto_tls ]]; then
            warn "Naive 需要受信任证书, no-auto-tls 下请自行把受信任证书放到 $is_tls_cer / $is_tls_key, 自签名证书客户端连不上."
        else
            [[ $is_main_start ]] && ask string is_use_domain "Naive 必须使用受信任证书, 请输入用于申请证书的域名:"
            [[ ! $is_use_domain ]] && err "Naive 必须使用受信任证书, 请提供域名: $is_sh_name add naive [port] [username] [password] [domain]"
        fi
    fi
    [[ $is_use_domain && ! $is_gen ]] && {
        [[ $is_no_auto_tls ]] && {
            err "no-auto-tls 模式下不会自动申请证书, 请去掉参数 ($is_use_domain)."
        }
        is_use_domain=${is_use_domain,,}
        is_valid_host "$is_use_domain" || {
            err "($is_use_domain) 不是一个有效的域名. $is_err_tips"
        }
        # 同域名已有其他节点时拒绝: 共用一个 Caddy 站点, 后加的会覆盖先加的
        if [[ ! $is_fix_all ]]; then
            is_host_used_by=$(host_used_by_other "$is_use_domain")
            [[ $is_host_used_by ]] && err "域名 ($is_use_domain) 已被节点 ($is_host_used_by) 使用, 同域名不能添加多个 TLS 节点, 请换域名或先删除旧节点."
            unset is_host_used_by
        fi
        get cert "$is_use_domain"
    }
    [[ $host ]] && ! is_valid_host "$host" && err "域名格式不正确: $host"
    if [[ $is_use_tls ]]; then
        if [[ ! $is_no_auto_tls && ! $is_caddy && ! $is_gen ]]; then
            [[ $(is_test port_used 80) || $(is_test port_used 443) ]] && {
                get_port
                is_http_port=$tmp_port
                get_port
                is_https_port=$tmp_port
                warn "端口 (80 或 443) 已经被占用, 你也可以考虑使用 no-auto-tls"
                msg "\n Caddy 将使用非标准端口 HTTP:$is_http_port HTTPS:$is_https_port, 但 Let's Encrypt 的 HTTP/TLS-ALPN 验证需要公网能访问 80/443, 非标准端口下证书很可能申请不到, 节点可能无法使用 (该域名已有 Caddy 证书时除外).\n"
                msg "建议先释放 80/443, 或改用 no-auto-tls 自备证书. 请确定是否继续???"
                pause || return 1
                is_default_http_port=$is_http_port
                is_default_https_port=$is_https_port
            }
            is_install_caddy=1
        fi
        [[ ! $host ]] && ask string host "请输入域名:" && host=${host,,}
        is_valid_host "$host" || err "域名格式不正确: $host"
        # 同域名已有其他节点时提前拒绝 (不等装完 Caddy/测完解析): 不同 TLS 协议
        # 共用 $host.conf 站点文件, 后加的会覆盖先加的反代配置.
        # fix-all 修既有节点不拦 (自己那个文件已排除, 既有冲突靠汇报人工处理).
        if [[ ! $is_gen && ! $is_fix_all && ! $is_no_auto_tls ]]; then
            is_host_used_by=$(host_used_by_other "$host")
            if [[ $is_host_used_by ]]; then
                err "域名 ($host) 已被节点 ($is_host_used_by) 使用, 同域名不能添加多个 TLS 节点, 请换域名或先删除旧节点."
                return 1
            fi
            unset is_host_used_by
        fi
        get host-test
    else
        if [[ $is_main_start ]]; then
            [[ ! $port ]] && ask string port "请输入端口:"
            case ${is_new_protocol,,} in
            socks)
                [[ ! $is_socks_user ]] && ask string is_socks_user "请设置用户名:"
                [[ ! $is_socks_pass ]] && ask string is_socks_pass "请设置密码:"
                ;;
            mixed)
                [[ ! $is_socks_user ]] && ask string is_socks_user "请设置用户名:"
                [[ ! $is_socks_pass ]] && ask string is_socks_pass "请设置密码:"
                ;;
            anytls)
                [[ ! $password ]] && ask string password "请设置密码:"
                ;;
            snell)
                [[ ! $password ]] && ask string password "请设置 PSK:"
                while [[ $is_ver != 5 && $is_ver != 6 ]]; do
                    [[ $is_ver ]] && msg "$is_err Snell 版本只能是 5 或 6, 请重新输入."
                    is_default_arg=5
                    ask string is_ver "请选择 Snell 版本 (5 或 6, 默认 [5]):"
                done
                ;;
            shadowtls)
                [[ ! $password ]] && ask string password "请设置密码:"
                while [[ $is_ver != 1 && $is_ver != 2 && $is_ver != 3 ]]; do
                    [[ $is_ver ]] && msg "$is_err ShadowTLS 版本只能是 1, 2 或 3, 请重新输入."
                    is_default_arg=3
                    ask string is_ver "请选择 ShadowTLS 版本 (1, 2 或 3, 默认 [3]):"
                done
                [[ ! $is_handshake ]] && {
                    is_default_arg=$is_random_servername
                    ask string is_handshake "请输入握手域名 (默认 [$is_random_servername]):"
                }
                ;;
            naive)
                [[ ! $is_socks_user ]] && ask string is_socks_user "请设置用户名:"
                [[ ! $is_socks_pass ]] && ask string is_socks_pass "请设置密码:"
                ;;
            shadowsocks)
                [[ ! $ss_method ]] && ask set_ss_method
                [[ ! $ss_password ]] && ask string ss_password "请设置密码:"
                ;;
            esac
        fi
    fi
    if [[ $is_new_protocol == 'Direct' ]]; then
        [[ ! $door_addr ]] && ask string door_addr "请输入目标地址:"
        is_valid_addr "$door_addr" || err "目标地址格式不正确: $door_addr"
        [[ ! $door_port ]] && ask string door_port "请输入目标端口:"
    fi
    if [[ $(grep 2022 <<<$ss_method) && -x $is_core_bin ]]; then
        [[ $ss_password ]] && {
            is_test_json=1
            create server Shadowsocks
            [[ ! $tmp_uuid ]] && get_uuid
            is_test_json_save=$(mktemp)
            cat <<<"$is_new_json" >"$is_test_json_save"
            "$is_core_bin" check -c "$is_test_json_save" &>/dev/null
            if [[ $? != 0 ]]; then
                warn "Shadowsocks 协议 ($ss_method) 不支持使用密码 ($(_red_bg $ss_password))\n\n你可以使用命令: $(_green $is_sh_name ss2022) 生成支持的密码.\n\n脚本将自动创建可用密码:)"
                ss_password=
                json_str=
            fi
            is_test_json=
            rm -f "$is_test_json_save"
        }
    fi
    if [[ $is_install_caddy ]]; then
        get install-caddy
    fi
    create server "$is_new_protocol" || return 1
    info
}
add_relay() {
    [[ $5 ]] && warn "多余参数已忽略: ${*:5}"
    # 先清上一轮状态: 否则会把中转加到上次查看/删除的节点上
    reset_node_state
    if [[ $1 ]]; then
        # 子串匹配可能命中多个节点改错对象: 精确文件名优先, 唯一子串才用, 多个直接报错
        is_relay_matches=()
        while IFS= read -r is_relay_f; do
            is_relay_matches+=("$is_relay_f")
        done < <(find "$is_conf_dir" -maxdepth 1 -type f -name '*.json' ! -name '*dynamic-port-*-link*' -printf '%f\n' 2>/dev/null | grep -F -i -- "$1")
        for is_relay_f in "${is_relay_matches[@]}"; do
            [[ ${is_relay_f,,} == "${1,,}" ]] && is_relay_file=$is_relay_f && break
        done
        [[ ! $is_relay_file && ${#is_relay_matches[@]} -eq 1 ]] && is_relay_file=${is_relay_matches[0]}
        if [[ ! $is_relay_file && ${#is_relay_matches[@]} -gt 1 ]]; then
            err "($1) 匹配到多个配置: ${is_relay_matches[*]}, 请使用完整文件名."
            return 1
        fi
        if [[ $is_relay_file ]]; then
            get info "$is_relay_file"
            relay_net=$net
            relay_server=$2
            relay_server_port=$3
            relay_server_password=$4
        else
            relay_server=$1
            relay_server_port=$2
            relay_server_password=$3
        fi
    else
        relay_server=$2
        relay_server_port=$3
        relay_server_password=$4
    fi
    [[ $relay_server == 'auto' ]] && relay_server=
    [[ $relay_server_port == 'auto' ]] && relay_server_port=
    [[ $relay_server_password == 'auto' ]] && relay_server_password=
    if [[ ! $relay_net ]]; then
        is_tmp_list=("Hysteria2" "Trojan" "TUIC" "Shadowsocks")
        ask list relay_net null "\n请选择中转协议:\n"
        case ${relay_net,,} in
        hysteria2 | hy | hy2) relay_net=hysteria2 ;;
        trojan) relay_net=trojan ;;
        tuic) relay_net=tuic ;;
        ss | shadowsocks) relay_net=ss ;;
        *) err "无法识别中转协议: $relay_net" ;;
        esac
    fi
    case $relay_net in
    hysteria2 | trojan | tuic | ss | shadowsocks) ;;
    *)
        msg "节点 ($is_config_file) 协议不支持直接中转, 默认使用 Hysteria2 作为中转协议."
        relay_net=hysteria2
        ;;
    esac
    case $relay_net in
    hysteria2) relay_protocol=Hysteria2 ;;
    trojan) relay_protocol=Trojan ;;
    ss | shadowsocks) relay_protocol=Shadowsocks ;;
    tuic) relay_protocol=TUIC ;;
    esac
    if [[ $relay_net == 'ss' || $relay_net == 'shadowsocks' ]]; then
        [[ ! $relay_method ]] && relay_method=$ss_method
        [[ ! $relay_method ]] && relay_method=$is_random_ss_method
        is_default_arg=$relay_method
        ask string relay_method "请选择中转加密方式 (直接回车使用: $relay_method):"
        is_tmp_use_type=$(find_ss_method "$relay_method")
        [[ ! $is_tmp_use_type ]] && err "($relay_method) 不是可用的加密方式."
        relay_method=$is_tmp_use_type
    fi
    if [[ ! $relay_password ]]; then
        if [[ $relay_net == 'ss' && $(grep 2022 <<<$relay_method) ]]; then
            relay_password=$(get ss2022 "$relay_method")
        else
            get_uuid
            relay_password=$tmp_uuid
        fi
    fi
    if [[ $is_config_file ]]; then
        relay_port=$port
    else
        [[ ! $relay_port ]] && {
            get_port
            relay_port=$tmp_port
            is_default_arg=$relay_port
            ask string relay_port "请设置中转监听端口 (直接回车使用: $relay_port):"
        }
    fi
    if [[ $relay_net == 'ss' && $(grep 2022 <<<$relay_method) ]]; then
        msg "Shadowsocks 2022 中转密码: $relay_password"
    else
        is_default_arg=$relay_password
        ask string relay_password "请设置中转密码/UUID (直接回车使用: $relay_password):"
    fi
    if [[ $relay_net == 'tuic' && ! $(is_test uuid $relay_password) ]]; then
        get_uuid
        relay_password=$tmp_uuid
        msg "已自动生成 TUIC UUID: $relay_password"
    fi
    [[ ! $relay_server ]] && {
        while :; do
            ask string relay_server "请输入落地服务器地址 (IP/域名):"
            [[ $(is_test domain "$relay_server") || $relay_server =~ : ]] && break
            msg "输入错误, 请输入正确的 IP 或域名"
        done
    }
    [[ ! $relay_server_port ]] && {
        while :; do
            echo -ne "请输入落地服务器端口:"
            IFS= read -r relay_server_port || [[ $relay_server_port ]] || { echo; exit 1; }
            relay_server_port=${relay_server_port//[[:space:]]/}
            [[ $(is_test port "$relay_server_port") ]] && break
            msg "输入错误, 请输入正确的端口 (1-65535)"
        done
    }
    if [[ ! $relay_server_password ]]; then
        if [[ $relay_net == 'ss' && $(grep 2022 <<<$relay_method) ]]; then
            relay_server_password=$(get ss2022 "$relay_method")
            msg "Shadowsocks 2022 落地密码: $relay_server_password"
        else
            is_default_arg=$relay_password
            ask string relay_server_password "请设置落地密码/UUID (直接回车使用: $relay_password):"
        fi
    fi
    # 参数传入的落地地址/端口没走 ask 校验, 这里统一验, 避免写出无效配置
    is_valid_addr "$relay_server" || err "($relay_server) 不是一个有效的落地服务器地址."
    must_test port "$relay_port" "($relay_port) 不是一个有效的中转监听端口."
    must_test port "$relay_server_port" "($relay_server_port) 不是一个有效的落地端口."
    # 中继密码/地址先经 jq --arg 转义成 JSON 字符串，再拼进配置，避免含 " 搞坏 JSON
    relay_password_j=$(jq -n --arg v "$relay_password" '$v')
    relay_server_j=$(jq -n --arg v "$relay_server" '$v')
    relay_server_password_j=$(jq -n --arg v "$relay_server_password" '$v')
    relay_method_j=$(jq -n --arg v "$relay_method" '$v')
    is_tls_key_j=$(jq -n --arg v "$is_tls_key" '$v')
    is_tls_cer_j=$(jq -n --arg v "$is_tls_cer" '$v')
    case $relay_net in
    hysteria2)
        is_relay_inbound="type:\"hysteria2\",listen:\"$is_listen_addr\",listen_port:$relay_port,users:[{password:$relay_password_j}],tls:{enabled:true,alpn:[\"h3\"],key_path:$is_tls_key_j,certificate_path:$is_tls_cer_j}"
        is_relay_outbound="type:\"hysteria2\",server:$relay_server_j,server_port:$relay_server_port,password:$relay_server_password_j,tls:{enabled:true,alpn:[\"h3\"],insecure:true}"
        ;;
    trojan)
        is_relay_inbound="type:\"trojan\",listen:\"$is_listen_addr\",listen_port:$relay_port,users:[{password:$relay_password_j}],tls:{enabled:true,key_path:$is_tls_key_j,certificate_path:$is_tls_cer_j}"
        is_relay_outbound="type:\"trojan\",server:$relay_server_j,server_port:$relay_server_port,password:$relay_server_password_j,tls:{enabled:true,insecure:true}"
        ;;
    tuic)
        is_relay_inbound="type:\"tuic\",listen:\"$is_listen_addr\",listen_port:$relay_port,users:[{uuid:$relay_password_j,password:$relay_password_j}],congestion_control:\"bbr\",tls:{enabled:true,alpn:[\"h3\"],key_path:$is_tls_key_j,certificate_path:$is_tls_cer_j}"
        is_relay_outbound="type:\"tuic\",server:$relay_server_j,server_port:$relay_server_port,uuid:$relay_server_password_j,password:$relay_server_password_j,congestion_control:\"bbr\",tls:{enabled:true,alpn:[\"h3\"],insecure:true}"
        ;;
    ss | shadowsocks)
        is_relay_inbound="type:\"shadowsocks\",listen:\"$is_listen_addr\",listen_port:$relay_port,method:$relay_method_j,password:$relay_password_j"
        is_relay_outbound="type:\"shadowsocks\",server:$relay_server_j,server_port:$relay_server_port,method:$relay_method_j,password:$relay_server_password_j"
        ;;
    esac
    is_relay_out_tag=relay-$relay_port
    if [[ $is_config_file ]]; then
        is_relay_out_obj=$(jq -c "{tag:\"$is_relay_out_tag\",$is_relay_outbound}" <<<{})
        # 再次加中转先清掉全部旧 relay 出站和指向旧 relay 的规则: 旧 tag 可能与新 tag
        # 不同 (如节点改过端口), 只删同 tag 会留下旧规则排在前面优先命中, 新中转不生效.
        is_new_json=$(jq --argjson ob "$is_relay_out_obj" --arg tag "$is_relay_out_tag" --arg inb "$is_config_file" '.outbounds=([.outbounds[]? | select(.tag != "direct" and (((.tag // "") | startswith("relay-")) | not))] + [{tag:"direct",type:"direct"}, $ob]) | .route=((.route // {}) | .final=(if (((.final // "") | startswith("relay-"))) then "direct" else (.final // "direct") end) | .rules=([.rules[]? | select((((.outbound // "") | startswith("relay-"))) | not)] + [{inbound:[$inb],action:"route",outbound:$tag}]))' "$is_conf_dir/$is_config_file")
        [[ $? != 0 || ! $is_new_json ]] && { err "生成中继配置失败, 原配置未改动."; return 1; }
        ensure_default_tls_cert "$is_new_json" || return 1
        write_json_file "$is_conf_dir/$is_config_file" "$is_new_json" || { err "写入中继配置失败, 原配置未改动."; return 1; }
        is_relay_on_node=1
    else
        is_config_name=$relay_protocol-Relay-$relay_port.json
        is_new_json=$(jq "{inbounds:[{tag:\"$is_config_name\",$is_relay_inbound}],outbounds:[{tag:\"$is_relay_out_tag\",$is_relay_outbound},{tag:\"direct\",type:\"direct\"}],route:{final:\"direct\",rules:[{inbound:[\"$is_config_name\"],action:\"route\",outbound:\"$is_relay_out_tag\"}]}}" <<<{})
        [[ $? != 0 || ! $is_new_json ]] && { err "生成中继配置失败."; return 1; }
        if [[ -f $is_conf_dir/$is_config_name ]]; then
            err "同名配置 ($is_config_name) 已存在, 拒绝覆盖. 如需重建请先删除旧配置."
            return 1
        fi
        ensure_default_tls_cert "$is_new_json" || return 1
        write_json_file "$is_conf_dir/$is_config_name" "$is_new_json" || { err "写入中继配置失败."; return 1; }
    fi
    manage restart
    unset host is_cert_domain
    get addr
    net=$relay_net
    case $relay_net in
    hysteria2) is_protocol=hysteria2 ;;
    trojan) is_protocol=trojan ;;
    tuic) is_protocol=tuic ;;
    ss | shadowsocks) is_protocol=shadowsocks ;;
    esac
    port=$relay_port
    password=$relay_password
    [[ $relay_net == 'tuic' ]] && uuid=$relay_password
    [[ $relay_net == 'ss' || $relay_net == 'shadowsocks' ]] && {
        ss_method=$relay_method
        ss_password=$relay_password
    }
    if [[ $is_relay_on_node ]]; then
        unset is_protocol
        info "$is_config_file"
        msg "\n$(_green 已给节点 $is_config_file 添加中转)\n"
    else
        info "$is_config_name"
        msg "\n$(_green 已添加中转节点: $is_config_name)\n"
    fi
    msg "中转协议 (protocol): $relay_protocol"
    [[ $relay_method ]] && msg "中转加密方式 (encryption): $relay_method"
    msg "落地地址 (remote addr): $relay_server"
    msg "落地端口 (remote port): $relay_server_port"
    msg "落地密码 (password): $relay_server_password"
    msg "客户端连接地址: 本机 IP + 中转端口 $relay_port"
}
get_cert() {
        is_cert_domain=${1,,}
        [[ ! $is_cert_domain ]] && err "请指定证书域名, 例如: $is_sh_name cert example.com"
        [[ ! $(grep -E '^[a-zA-Z0-9]([a-zA-Z0-9_.-]*[a-zA-Z0-9])?\.[a-zA-Z]{2,}$' <<<"$is_cert_domain") ]] && {
            err "($is_cert_domain) 不是一个有效的域名."
        }
        is_cert_dir=$is_caddy_data/certificates
        is_cert_crt=$(ls -t "$is_cert_dir"/*/"$is_cert_domain"/"$is_cert_domain".crt 2>/dev/null | head -n1)
        [[ $is_cert_crt && ! -f ${is_cert_crt%.crt}.key ]] && is_cert_crt=
        if [[ $(type -P openssl) && $is_cert_crt ]] && ! openssl x509 -in "$is_cert_crt" -noout -checkend 0 &>/dev/null; then
            warn "($is_cert_domain) 的证书已过期, 重新申请."
            is_cert_crt=
        fi
        if [[ $is_cert_crt ]]; then
            # 复用证书必须保证 Caddy 还会续期: 没有对应站点配置时 Caddy 不会管这张证书,
            # 补建站点 (已有站点不覆盖, 避免冲掉 tls 节点的反代配置); 没装 Caddy 先装.
            if [[ ! $is_caddy ]]; then
                get install-caddy
                is_install_caddy=1
            fi
            if [[ ! -f $is_caddy_conf/$is_cert_domain.conf ]]; then
                create caddy cert || err "为 ($is_cert_domain) 创建 Caddy 站点失败, 请检查 Caddy 配置."
                [[ -f $is_caddy_conf/$is_cert_domain.conf ]] || warn "为 ($is_cert_domain) 创建 Caddy 续期站点失败, 证书到期后可能无法自动续期, 请检查 Caddy."
            fi
            if [[ $(type -P openssl) ]] && ! openssl x509 -in "$is_cert_crt" -noout -checkend 604800 &>/dev/null; then
                warn "($is_cert_domain) 的证书将在 7 天内到期, Caddy 应自动续期, 请确认 Caddy 正常运行且 80/443 可从公网访问."
            fi
        else
            [[ ! $is_caddy ]] && {
                get install-caddy
                is_install_caddy=1
            }
            create caddy cert || err "为 ($is_cert_domain) 创建 Caddy 站点失败, 请检查 Caddy 配置."
            msg "\n等待 Caddy 为 $(_green $is_cert_domain) 签发证书 (最长 60 秒)...\n"
            for is_tmp_i in $(seq 1 30); do
                sleep 2
                is_cert_crt=$(ls -t "$is_cert_dir"/*/"$is_cert_domain"/"$is_cert_domain".crt 2>/dev/null | head -n1)
                [[ ! $is_cert_crt ]] && continue
                [[ ! -f ${is_cert_crt%.crt}.key ]] && {
                    is_cert_crt=
                    continue
                }

                if [[ $(type -P openssl) ]] && ! openssl x509 -in "$is_cert_crt" -noout -checkend 0 &>/dev/null; then
                    is_cert_crt=
                    continue
                fi
                break
            done
            [[ ! $is_cert_crt ]] && {
                err "Caddy 未能为 ($is_cert_domain) 签发证书.\n\n请检查: \n  1. 域名 ($is_cert_domain) 是否已解析到本机 IP\n  2. 80 与 443 端口是否可从公网访问\n  3. Caddy 是否正常运行: $(_yellow systemctl status caddy)"
            }
        fi
        is_cert_key=${is_cert_crt%.crt}.key
        is_cert_end=$(openssl x509 -in "$is_cert_crt" -noout -enddate 2>/dev/null | sed 's/notAfter=//')
        is_tls_cer=$is_cert_crt
        is_tls_key=$is_cert_key
        msg "\n受信任证书: $(_green $is_cert_crt)\n到期时间: $(_cyan ${is_cert_end:-未知}) (Caddy 会自动续期)\n"
}
get_client_json() {
        is_client_id_json=
        is_client_type=${is_protocol,,}
        local is_insecure_bool=true is_reality_bool=false is_client_snell_ver=4
        if cert_is_trusted || [[ $is_caddy && $host && ! $is_no_auto_tls && $(grep -E '^(ws|h2|http|httpupgrade)$' <<<$net_type) ]]; then
            is_insecure_bool=false
        fi
        [[ $is_reality ]] && is_reality_bool=true
        [[ $port =~ ^[0-9]+$ ]] || return
        case $is_client_type in
        vmess | vless | trojan | anytls | hysteria2 | tuic | shadowsocks | socks | mixed | snell | naive | shadowtls) ;;
        *)
            unset is_client_type
            return
            ;;
        esac
        [[ $is_client_type == 'mixed' ]] && is_client_type=socks
        if [[ $is_client_type == 'snell' ]]; then
            # sing-box outbound 的 version 只有 4/6: 官方说明 v5 线协议与 v4 相同
            # (除不提供的 QUIC proxy), 故不提供 v5 client, v5 节点生成 4 即可连;
            # v6 生成 6. 其他版本不生成, 返回空由调用方报错不支持.
            case $is_ver in
            4 | 5) is_client_snell_ver=4 ;;
            6) is_client_snell_ver=6 ;;
            *) return ;;
            esac
        fi
        if [[ $is_client_type == 'shadowtls' ]]; then
            [[ $is_stls_inner_method && $is_stls_inner_password ]] || return
            is_client_id_json=$(jq -n --arg server "$is_addr" --argjson port "$port" --arg method "$is_stls_inner_method" --arg innerpass "$is_stls_inner_password" --arg password "$password" --argjson ver "${is_ver:-3}" --arg handshake "$is_stls_handshake_addr" '[{tag:"ss-out",type:"shadowsocks",method:$method,password:$innerpass,detour:"shadowtls-out"}, ({tag:"shadowtls-out",type:"shadowtls",server:$server,server_port:$port,version:$ver,domain_resolver:"local",tls:{enabled:true,server_name:$handshake}} + (if $ver == 1 then {} else {password:$password} end))]')
            return
        fi
        # 全部字段经 jq --arg 传入, 密码/路径含引号空格也不会搞坏 JSON
        is_client_id_json=$(jq -n --arg type "$is_client_type" --arg server "$is_addr" --argjson port "$port" --arg uuid "$uuid" --arg password "$password" --arg username "$is_socks_user" --arg userpass "$is_socks_pass" --arg method "$ss_method" --arg sspass "$ss_password" --argjson snellver "$is_client_snell_ver" --arg net "$net" --arg nettype "$net_type" --arg host "$host" --arg path "$path" --arg servername "${host:-$is_addr}" --arg realityname "$is_servername" --arg pubkey "$is_public_key" --argjson insecure "$is_insecure_bool" --argjson reality "$is_reality_bool" '
            {tag:"client",type:$type,server:$server,server_port:$port,domain_resolver:"local"}
            + (if $type == "vmess" then {uuid:$uuid,security:"auto",alter_id:0}
               elif $type == "vless" then {uuid:$uuid} + (if $reality and (($nettype | contains("http")) | not) then {flow:"xtls-rprx-vision"} else {} end)
               elif $type == "tuic" then {uuid:$uuid,password:$password,congestion_control:"bbr"}
               elif $type == "shadowsocks" then {method:$method,password:$sspass}
               elif $type == "socks" then {version:"5",username:$username,password:$userpass}
               elif $type == "snell" then {psk:$password,version:$snellver}
               elif $type == "naive" then {username:$username,password:$userpass}
               else {password:$password} end)
            + (if $net == "ws" then {transport:({type:"ws",path:$path,max_early_data:2048,early_data_header_name:"Sec-WebSocket-Protocol"} + (if $host != "" then {headers:{host:$host}} else {} end))}
               elif $net == "h2" or $net == "http" then {transport:({type:"http"} + (if $path != "" then {path:$path} else {} end) + (if $host != "" then {host:[$host]} else {} end))}
               elif $net == "httpupgrade" then {transport:({type:"httpupgrade",path:$path} + (if $host != "" then {host:$host} else {} end))}
               elif $net == "quic" then {transport:{type:"quic"}}
               elif $reality and ($nettype | contains("http")) then {transport:{type:"http"}}
               else {} end)
            + (if $type == "vmess" or $type == "vless" then
                   if $reality then {tls:{enabled:true,server_name:$realityname,utls:{enabled:true,fingerprint:"chrome"},reality:{enabled:true,public_key:$pubkey,short_id:""}}}
                   elif $net == "quic" then {tls:{enabled:true,server_name:$servername,alpn:["h3"],insecure:$insecure}}
                   elif $host != "" then {tls:{enabled:true,server_name:$servername,insecure:$insecure}}
                   else {} end
               elif $type == "trojan" or $type == "anytls" then {tls:{enabled:true,server_name:$servername,insecure:$insecure}}
               elif $type == "naive" then {tls:{enabled:true,server_name:$servername}}
               elif $type == "hysteria2" or $type == "tuic" then {tls:{enabled:true,server_name:$servername,alpn:["h3"],insecure:$insecure}}
               else {} end)
            | if .tls and .tls.insecure == false then del(.tls.insecure) else . end')
}
get_install_caddy() {
        _green "\n安装 Caddy 实现自动配置 TLS.\n"
        load download.sh
        download caddy
        [[ -x $is_caddy_bin ]] || err "安装 Caddy 失败：$is_caddy_bin 不存在或不可执行."
        load systemd.sh
        install_service caddy &>/dev/null || err "安装 Caddy 服务失败."
        [[ -f /lib/systemd/system/caddy.service ]] || err "安装 Caddy 服务失败：unit 文件未生成."
        is_caddy=1
        _green "安装 Caddy 成功.\n"
}
get_reinstall() {
        is_install_sh=$(cat $is_sh_dir/install.sh)
        [[ $? != 0 || ! $is_install_sh ]] && err "无法读取 install.sh, 取消重装."
        uninstall || return 1
        bash <<<$is_install_sh
}
get_test_run() {
        systemctl list-units --full -all &>/dev/null
        [[ $? != 0 ]] && {
            _yellow "\n无法执行测试, 请检查 systemctl 状态.\n"
            return
        }
        is_no_manage_msg=1
        if ! is_service_running "$is_core"; then
            _yellow "\n测试运行 $is_core_name ..\n"
            manage start &>/dev/null
            if [[ $is_run_fail == $is_core ]]; then
                _red "$is_core_name 运行失败信息:"
                $is_core_bin run -c $is_config_json -C $is_conf_dir
            else
                _green "\n测试通过, 已启动 $is_core_name ..\n"
            fi
        else
            _green "\n$is_core_name 正在运行, 跳过测试\n"
        fi
        if [[ $is_caddy ]]; then
            if ! is_service_running caddy; then
                _yellow "\n测试运行 Caddy ..\n"
                manage start caddy &>/dev/null
                if [[ $is_run_fail == 'caddy' ]]; then
                    _red "Caddy 运行失败信息:"
                    $is_caddy_bin run --config $is_caddyfile
                else
                    _green "\n测试通过, 已启动 Caddy ..\n"
                fi
            else
                _green "\nCaddy 正在运行, 跳过测试\n"
            fi
        fi
        # 只在测试运行期间静默 manage 的失败提示, 不能留到后面的操作
        unset is_no_manage_msg
}
get_addr() {
        is_addr=$host
        [[ ! $is_addr ]] && is_addr=$is_cert_domain
        [[ ! $is_addr ]] && {
            get_ip
            is_addr=$ip
        }
}
get_new() {
        [[ ! $host ]] && get_ip
        [[ ! $port ]] && get_port && port=$tmp_port
        [[ ! $uuid ]] && get_uuid && uuid=$tmp_uuid
}
get_file() {
        unset is_auto_get_config
        is_file_str=$1
        if [[ ! $is_file_str ]]; then
            readarray -d '' -t is_all_json < <(find "$is_conf_dir" -maxdepth 1 -type f -name '*.json' ! -name '*dynamic-port-*-link*' -printf '%f\0' | head -z -n 200)
        else
            readarray -d '' -t is_all_json < <(find "$is_conf_dir" -maxdepth 1 -type f -name '*.json' -printf '%f\0' | grep -z -F -i "$is_file_str" | grep -z -v 'dynamic-port-.*-link' | head -z -n 200)
        fi
        [[ ! $is_all_json ]] && err "无法找到相关的配置文件: $1"
        [[ ${#is_all_json[@]} -eq 1 ]] && is_config_file=$is_all_json && is_auto_get_config=1
        [[ ! $is_config_file ]] && {
            [[ $is_dont_auto_exit ]] && return
            ask get_config_file
        }
}
get_info() {
        # 先清上一个节点的状态, 否则 reality/证书域名/https 端口/ShadowTLS 内层会串到下一个节点
        unset is_reality is_cert_domain is_tmp_https_port is_stls_detour is_stls_inner_port is_stls_inner_method is_stls_inner_password
        is_https_port=$is_default_https_port
        # 证书路径先恢复默认, 再用本节点 json 里的覆盖: 否则上一个节点的受信任证书
        # 路径会串到没有证书路径的节点 (链接误判受信任, fix 时写进别的节点)
        is_tls_key=$is_default_tls_key
        is_tls_cer=$is_default_tls_cer
        # 显式指定文件时强制重新选文件, 不能沿用上次的 is_config_file
        [[ $1 ]] && unset is_config_file
        get file "$1"
        if [[ $is_config_file ]]; then
            # 只去掉整行注释，值里含 // 的内容不再被截断
            is_json_str=$(sed '/^[[:space:]]*\/\//d' "$is_conf_dir/$is_config_file")
            jq -e . <<<"$is_json_str" &>/dev/null
            [[ $? != 0 ]] && err "无法读取此文件: $is_config_file"
            # 公钥按 tag 前缀 public_key_ 找, 不能按 outbounds 下标读: 加中转后
            # 出站顺序变成 [public_key_*, direct, relay-*], 下标读会把 direct 当公钥
            is_up_var_set=(null is_protocol port uuid password username ss_method ss_password door_port door_addr net_type path host is_servername is_private_key is_tls_key_json is_tls_cer_json is_ver is_psk is_handshake is_handshake_port is_public_key)
            is_json_queries=('.inbounds[0].type' '.inbounds[0].listen_port' '.inbounds[0].users[0].uuid' '.inbounds[0].users[0].password' '.inbounds[0].users[0].username' '.inbounds[0].method' '.inbounds[0].password' '.inbounds[0].override_port' '.inbounds[0].override_address' '.inbounds[0].transport.type' '.inbounds[0].transport.path' '((.inbounds[0].transport.host // .inbounds[0].transport.headers.host // empty) | if type == "array" then .[0] else . end)' '.inbounds[0].tls.server_name' '.inbounds[0].tls.reality.private_key' '.inbounds[0].tls.key_path' '.inbounds[0].tls.certificate_path' '.inbounds[0].version' '.inbounds[0].psk' '.inbounds[0].handshake.server' '.inbounds[0].handshake.server_port' '([.outbounds[]?.tag | select((. // "") | startswith("public_key_"))][0] // empty)')
            [[ $is_debug ]] && msg "\n------------- debug: $is_config_file -------------"
            i=0
            for is_json_q in "${is_json_queries[@]}"; do
                ((i++))
                printf -v "${is_up_var_set[$i]}" '%s' "$(jq -r "$is_json_q // empty" <<<"$is_json_str")"
                [[ $is_debug ]] && msg "$i-${is_up_var_set[$i]}: ${!is_up_var_set[$i]}"
            done
            if [[ $is_handshake && $is_handshake_port && $is_handshake_port != 443 ]]; then
                [[ $is_handshake == *:* ]] && is_handshake="[$is_handshake]:$is_handshake_port" || is_handshake="$is_handshake:$is_handshake_port"
            fi
            unset is_handshake_port

            [[ $is_tls_key_json ]] && is_tls_key=$is_tls_key_json
            [[ $is_tls_cer_json ]] && is_tls_cer=$is_tls_cer_json

            [[ $is_tls_cer == $is_caddy_data/* ]] && is_cert_domain=$(basename "$(dirname "$is_tls_cer")")
            if [[ $is_private_key ]]; then
                is_reality=1
                net_type+=reality
                is_public_key=${is_public_key/public_key_/}
            fi
            is_socks_user=$username
            is_socks_pass=$password
            is_config_name=$is_config_file
            if [[ $is_caddy && $host && -f $is_caddy_conf/$host.conf ]]; then
                is_tmp_https_port=$(grep -E -o "$host:[1-9][0-9]?+" "$is_caddy_conf/$host.conf" | sed s/.*://)
            fi
            if [[ $is_protocol == 'shadowtls' ]]; then
                is_stls_detour=$(jq -r '.inbounds[0].detour // empty' <<<"$is_json_str")
                if [[ $(jq -r '.inbounds[1].type // empty' <<<"$is_json_str") == 'shadowsocks' ]]; then
                    is_stls_inner_port=$(jq -r '.inbounds[1].listen_port // empty' <<<"$is_json_str")
                    is_stls_inner_method=$(jq -r '.inbounds[1].method // empty' <<<"$is_json_str")
                    is_stls_inner_password=$(jq -r '.inbounds[1].password // empty' <<<"$is_json_str")
                fi
            fi
            [[ $is_tmp_https_port ]] && is_https_port=$is_tmp_https_port
            [[ $is_client && $host && $is_https_port && $(grep -E '^(ws|h2|http|httpupgrade)$' <<<$net_type) ]] && port=$is_https_port
            get protocol "$is_protocol-$net_type"
        fi
}
get_protocol() {
        get addr
        is_lower=${1,,}
        net=
        # 用户输入先经 jq --arg 转义成 JSON 字符串，再拼进配置，避免含 " 搞坏 JSON
        uuid_j=$(jq -n --arg v "$uuid" '$v')
        door_addr_j=$(jq -n --arg v "$door_addr" '$v')
        host_j=$(jq -n --arg v "$host" '$v')
        is_tls_key_j=$(jq -n --arg v "$is_tls_key" '$v')
        is_tls_cer_j=$(jq -n --arg v "$is_tls_cer" '$v')
        is_users="users:[{uuid:$uuid_j}]"
        is_tls_json="tls:{enabled:true,alpn:[\"h3\"],key_path:$is_tls_key_j,certificate_path:$is_tls_cer_j}"
        case $is_lower in
        vmess*)
            is_protocol=vmess
            # 只认协议名: vmess-tcp 或 info 读到的 vmess- (无 transport) 才是 TCP;
            # 不能看 net_type/is_up_var_set 状态, 改协议时会把 VMess-WS 误判成 TCP 吞掉 transport
            [[ $is_lower == 'vmess-tcp' || $is_lower == 'vmess-' || $is_lower == 'vmess' ]] && net=tcp && json_str=$is_users
            ;;
        vless*)
            is_protocol=vless
            ;;
        tuic*)
            net=tuic
            is_protocol=$net
            [[ ! $password ]] && password=$uuid
            password_j=$(jq -n --arg v "$password" '$v')
            is_users="users:[{uuid:$uuid_j,password:$password_j}]"
            json_str="$is_users,congestion_control:\"bbr\",$is_tls_json"
            ;;
        trojan*)
            is_protocol=trojan
            [[ ! $password ]] && password=$uuid
            password_j=$(jq -n --arg v "$password" '$v')
            is_users="users:[{password:$password_j}]"
            [[ ! $host ]] && {
                net=trojan
                json_str="$is_users,${is_tls_json/alpn\:\[\"h3\"\],/}"
            }
            ;;
        hysteria2*)
            net=hysteria2
            is_protocol=$net
            [[ ! $password ]] && password=$uuid
            password_j=$(jq -n --arg v "$password" '$v')
            json_str="users:[{password:$password_j}],$is_tls_json"
            ;;
        shadowsocks*)
            net=ss
            is_protocol=shadowsocks
            [[ ! $ss_method ]] && ss_method=$is_random_ss_method
            [[ ! $ss_password ]] && {
                ss_password=$uuid
                [[ $(grep 2022 <<<$ss_method) ]] && ss_password=$(get ss2022 "$ss_method")
            }
            ss_method_j=$(jq -n --arg v "$ss_method" '$v')
            ss_password_j=$(jq -n --arg v "$ss_password" '$v')
            json_str="method:$ss_method_j,password:$ss_password_j"
            ;;
        direct*)
            net=direct
            is_protocol=$net
            [[ $door_addr ]] || { err "Direct 目标地址不能为空."; return 1; }
            [[ $door_port =~ ^[0-9]+$ ]] && ((10#$door_port >= 1 && 10#$door_port <= 65535)) || { err "Direct 目标端口不正确: $door_port"; return 1; }
            json_str="override_port:$door_port,override_address:$door_addr_j"
            ;;
        socks*)
            net=socks
            is_protocol=$net
            [[ ! $is_socks_user ]] && is_socks_user=AiMi
            [[ ! $is_socks_pass ]] && is_socks_pass=$uuid
            is_socks_user_j=$(jq -n --arg v "$is_socks_user" '$v')
            is_socks_pass_j=$(jq -n --arg v "$is_socks_pass" '$v')
            json_str="users:[{username: $is_socks_user_j, password: $is_socks_pass_j}]"
            ;;
        anytls*)
            net=anytls
            is_protocol=$net
            [[ ! $password ]] && password=$uuid
            password_j=$(jq -n --arg v "$password" '$v')
            json_str="users:[{password:$password_j}],${is_tls_json/alpn\:\[\"h3\"\],/}"
            ;;
        mixed*)
            net=mixed
            is_protocol=$net
            [[ ! $is_socks_user ]] && is_socks_user=AiMi
            [[ ! $is_socks_pass ]] && is_socks_pass=$uuid
            is_socks_user_j=$(jq -n --arg v "$is_socks_user" '$v')
            is_socks_pass_j=$(jq -n --arg v "$is_socks_pass" '$v')
            json_str="users:[{username: $is_socks_user_j, password: $is_socks_pass_j}]"
            ;;
        snell*)
            net=snell
            is_protocol=$net
            [[ ! $password && $is_psk ]] && password=$is_psk
            [[ ! $password ]] && password=$uuid
            password_j=$(jq -n --arg v "$password" '$v')
            [[ ! $is_ver ]] && is_ver=5
            [[ $is_ver != 5 && $is_ver != 6 ]] && { err "Snell 版本只能是 5 或 6, 当前: $is_ver"; return 1; }
            if [[ $is_ver == 6 ]]; then
                is_psk_bytes=$(printf %s "$password" | wc -c)
                is_psk_bytes=${is_psk_bytes// /}
                [[ $is_psk_bytes -lt 12 || $is_psk_bytes -gt 255 ]] && {
                    err "Snell v6 的 psk 长度需要 12-255 字节, 当前: $is_psk_bytes 字节"
                    return 1
                }
            fi
            json_str="version:$is_ver,psk:$password_j"
            ;;
        shadowtls*)
            net=shadowtls
            is_protocol=$net
            [[ ! $password && $is_psk ]] && password=$is_psk
            [[ ! $password && $ss_password ]] && password=$ss_password
            [[ ! $password ]] && password=$uuid
            password_j=$(jq -n --arg v "$password" '$v')
            [[ ! $is_ver ]] && is_ver=3
            [[ $is_ver != 1 && $is_ver != 2 && $is_ver != 3 ]] && {
                err "ShadowTLS 版本只能是 1, 2 或 3, 当前: $is_ver"
                return 1
            }
            [[ ! $is_handshake ]] && is_handshake=$is_random_servername
            # 握手地址: 域名/IPv4/IPv6, 可带端口 (IPv6 带端口写 [addr]:port)
            if [[ $is_handshake =~ ^\[(.+)\]:([0-9]+)$ ]]; then
                is_stls_handshake_addr=${BASH_REMATCH[1]}
                is_stls_handshake_port=${BASH_REMATCH[2]}
            elif [[ $is_handshake =~ ^\[(.+)\]$ ]]; then
                is_stls_handshake_addr=${BASH_REMATCH[1]}
                is_stls_handshake_port=443
            elif [[ $is_handshake =~ ^([^:]+):([0-9]+)$ ]]; then
                is_stls_handshake_addr=${BASH_REMATCH[1]}
                is_stls_handshake_port=${BASH_REMATCH[2]}
            else
                is_stls_handshake_addr=$is_handshake
                is_stls_handshake_port=443
            fi
            if [[ $is_stls_handshake_port -lt 1 || $is_stls_handshake_port -gt 65535 ]] || ! { is_valid_host "$is_stls_handshake_addr" || [[ $is_stls_handshake_addr =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || [[ $is_stls_handshake_addr =~ ^[0-9a-fA-F:]+$ && $is_stls_handshake_addr == *:* ]]; }; then
                err "($is_handshake) 不是一个有效的握手地址, 例如: www.bing.com 或 www.bing.com:443"
                return 1
            fi
            [[ $is_ver == 1 ]] && password=
            is_stls_handshake_addr_j=$(jq -n --arg v "$is_stls_handshake_addr" '$v')
            is_stls_handshake="handshake:{server:$is_stls_handshake_addr_j,server_port:$is_stls_handshake_port}"
            case $is_ver in
            1)
                json_str="version:1,$is_stls_handshake"
                ;;
            2)
                json_str="version:2,password:$password_j,$is_stls_handshake"
                ;;
            3)
                json_str="version:3,users:[{password:$password_j}],$is_stls_handshake"
                ;;
            esac
            # 手动 detour 指向别处时保留; 自动配套的内层入站由 create server 补 detour
            [[ $is_stls_detour && ! $is_stls_inner_port ]] && json_str="$json_str,detour:$(jq -n --arg v "$is_stls_detour" '$v')"
            ;;
        naive*)
            net=naive
            is_protocol=$net
            [[ ! $is_socks_user ]] && is_socks_user=AiMi
            [[ ! $is_socks_pass ]] && is_socks_pass=$uuid
            is_socks_user_j=$(jq -n --arg v "$is_socks_user" '$v')
            is_socks_pass_j=$(jq -n --arg v "$is_socks_pass" '$v')
            json_str="users:[{username: $is_socks_user_j, password: $is_socks_pass_j}],tls:{enabled:true,key_path:$is_tls_key_j,certificate_path:$is_tls_cer_j}"
            ;;
        *)
            err "无法识别协议: $is_config_file"
            ;;
        esac
        [[ $net ]] && return
        is_path_host_json=
        [[ $host && $is_lower =~ "tls" ]] && {
            [[ ! $path ]] && path="/$uuid"
            path_j=$(jq -n --arg v "$path" '$v')
            is_path_host_json=",path:$path_j"
        }
        case $is_lower in
        *quic*)
            net=quic
            is_json_add="$is_tls_json,transport:{type:\"$net\"}"
            ;;
        *ws*)
            net=ws
            is_json_add="transport:{type:\"$net\"$is_path_host_json${host:+,headers:{host:$host_j}},max_early_data:2048,early_data_header_name:\"Sec-WebSocket-Protocol\"}"
            ;;
        *reality*)
            net=reality
            [[ ! $is_servername ]] && is_servername=$is_random_servername
            [[ ! $is_private_key ]] && get_pbk
            is_servername_j=$(jq -n --arg v "$is_servername" '$v')
            is_private_key_j=$(jq -n --arg v "$is_private_key" '$v')
            is_json_add="tls:{enabled:true,server_name:$is_servername_j,reality:{enabled:true,handshake:{server:$is_servername_j,server_port:443},private_key:$is_private_key_j,short_id:[\"\"]}}"
            [[ $is_lower =~ "http" ]] && {
                is_json_add="$is_json_add,transport:{type:\"http\"}"
            } || {
                is_users=${is_users/uuid/flow:\"xtls-rprx-vision\",uuid}
            }
            ;;
        *http* | *h2*)
            net=http
            [[ $is_lower =~ "up" ]] && net=httpupgrade
            # host 写官方校验字段 transport.host (http 数组 / httpupgrade 字符串), 不写 headers.host
            if [[ $net == 'httpupgrade' ]]; then
                is_json_add="transport:{type:\"$net\"$is_path_host_json${host:+,host:$host_j}}"
            else
                is_json_add="transport:{type:\"$net\"${host:+,host:[$host_j]}$is_path_host_json}"
            fi
            [[ $is_lower =~ "h2" || ! $is_lower =~ "httpupgrade" && $host ]] && {
                net=h2

                [[ ! $is_caddy || $is_no_auto_tls ]] && {
                    is_json_add="${is_tls_json/alpn\:\[\"h3\"\],/},$is_json_add"
                }
            }
            ;;
        *)
            err "无法识别传输协议: $is_config_file"
            ;;
        esac
        json_str="$is_users,$is_json_add"
}
get_host_test() {
        # fix-all 批量修复不做域名解析测试: 解析不对时会弹交互确认, 批量流程会卡住
        [[ $is_no_auto_tls || $is_gen || $is_fix_all ]] && return
        get_ip
        get ping
        if [[ ! $(grep -F "$ip" <<<$is_host_dns) ]]; then
            msg "\n请将 ($(_red_bg $host)) 解析到 ($(_red_bg $ip))"
            msg "\n如果使用 Cloudflare, 在 DNS 那; 关闭 (Proxy status / 代理状态), 即是 (DNS only / 仅限 DNS)"
            ask string y "我已经确定解析 [y]:"
            get ping
            if [[ ! $(grep -F "$ip" <<<$is_host_dns) ]]; then
                _cyan "\n测试结果: $is_host_dns"
                err "域名 ($host) 没有解析到 ($ip)"
            fi
        fi
}
get_ss2022() {
        # 2022-blake3-aes-128-gcm 的密钥是 16 字节, 其余 2022 方法是 32 字节
        local is_ss_len=32
        [[ $1 == *128* ]] && is_ss_len=16
        "$is_core_bin" generate rand "$is_ss_len" --base64
}
get_ping() {
        is_dns_type="a"
        [[ $(grep ":" <<<$ip) ]] && is_dns_type="aaaa"
        is_host_dns=$(_wget -t 1 -T 5 -qO- --header="accept: application/dns-json" "https://one.one.one.one/dns-query?name=$(jq -rn --arg v "$host" '$v|@uri')&type=$is_dns_type")
}
get_log() {
        msg "\n 提醒: 按 $(_green Ctrl + C) 退出\n"
        if [[ $1 == 'log' ]]; then
            tail -f $is_log_dir/access.log
        else

            tail -f $is_log_dir/access.log | grep -i --line-buffered -E 'ERROR|WARN|FATAL|PANIC'
        fi
}
get() {
    case $1 in
    addr)
        get_addr
        ;;
    new)
        get_new
        ;;
    file)
        get_file "$2"
        ;;
    info)
        get_info "$2"
        ;;
    protocol)
        get_protocol "$2"
        ;;
    host-test)
        get_host_test
        ;;
    ssss | ss2022)
        get_ss2022 "$2"
        ;;
    ping)
        get_ping
        ;;
    log | logerr)
        get_log "$1"
        ;;
    install-caddy)
        get_install_caddy
        ;;
    reinstall)
        get_reinstall
        ;;
    test-run)
        get_test_run
        ;;
    cert)
        get_cert "$2"
        ;;
    client-json)
        get_client_json
        ;;
    esac
}

array_del() {
    local is_ad_name=$1 is_ad_val=$2
    eval "local is_ad_src=(\"\${${is_ad_name}[@]}\")"
    local is_ad_out=() is_ad_v
    for is_ad_v in "${is_ad_src[@]}"; do
        [[ $is_ad_v == "$is_ad_val" ]] && continue
        is_ad_out+=("$is_ad_v")
    done
    eval "$is_ad_name=(\"\${is_ad_out[@]}\")"
}
# 按下标同时删除两个并行数组的同一位置：$1=下标数组名 $2=值数组名 $3=要删除的下标值
# （is_info_show 与 is_info_str 靠下标对齐，按值删 is_info_str 会误删恰好等于该值的字段）
array_del_pair() {
    local is_adp_show_name=$1 is_adp_str_name=$2 is_adp_val=$3
    eval "local is_adp_show=(\"\${${is_adp_show_name}[@]}\")"
    eval "local is_adp_str=(\"\${${is_adp_str_name}[@]}\")"
    local is_adp_out_show=() is_adp_out_str=() is_adp_i
    for is_adp_i in "${!is_adp_show[@]}"; do
        [[ ${is_adp_show[$is_adp_i]} == "$is_adp_val" ]] && continue
        is_adp_out_show+=("${is_adp_show[$is_adp_i]}")
        [[ $is_adp_i -lt ${#is_adp_str[@]} ]] && is_adp_out_str+=("${is_adp_str[$is_adp_i]}")
    done
    eval "$is_adp_show_name=(\"\${is_adp_out_show[@]}\")"
    eval "$is_adp_str_name=(\"\${is_adp_out_str[@]}\")"
}
info_transport() {
        if [[ $host ]]; then
            is_color=45
            is_can_change=(0 1 2 3 5)
            is_info_show=(0 1 2 3 4 6 7 8)
            is_tmp_info_port=$is_https_port

            if [[ $net == 'quic' ]]; then
                is_tmp_info_port=$port
                [[ ! $is_trusted_cert ]] && is_insecure=1
                [[ $is_insecure ]] && is_info_show+=(20)
            fi
            is_info_uuid=$uuid
            [[ $is_protocol == 'vmess' ]] && {
                is_vmess_url=$(jq -cn --arg ps "AiMi-$net-$host" --arg add "$is_addr" --arg port "$is_tmp_info_port" --arg id "$uuid" --arg net "$net" --arg host "$host" --arg path "$path" '{v:"2",ps:$ps,add:$add,port:$port,id:$id,aid:"0",net:$net,host:$host,path:$path,tls:"tls"}')
                is_url=vmess://$(printf %s "$is_vmess_url" | base64 -w 0)
            } || {
                [[ $is_protocol == "trojan" ]] && {
                    is_info_uuid=$password
                    is_can_change=(0 1 2 3 4)
                    is_info_show=(0 1 2 10 4 6 7 8)
                }
                if [[ $is_protocol == 'trojan' ]]; then
                    is_url="$is_protocol://$(url_encode "$is_info_uuid")@$(url_addr "$host"):$is_tmp_info_port?security=tls&type=$net&host=$(url_encode "$host")&path=$(url_encode "$path")"
                else
                    is_url="$is_protocol://$(url_encode "$is_info_uuid")@$(url_addr "$host"):$is_tmp_info_port?encryption=none&security=tls&type=$net&host=$(url_encode "$host")&path=$(url_encode "$path")"
                fi
                [[ $net == 'quic' ]] && is_url+="&alpn=h3&sni=$(url_encode "$host")"
                [[ $net == 'quic' && ! $is_trusted_cert ]] && is_url+="&allowInsecure=1"
                is_url+="#AiMi-$net-$host"
            }
            [[ $is_caddy ]] && is_can_change+=(11)
            is_info_str=("$is_protocol" "$is_addr" "$is_tmp_info_port" "$is_info_uuid" "$net" "$host" "$path" 'tls')
            [[ $net == 'quic' && $is_insecure ]] && is_info_str+=(true)
        else
            is_type=none
            is_can_change=(0 1 5)
            is_info_show=(0 1 2 3 4)
            is_info_net=$net
            is_info_str=("$is_protocol" "$is_addr" "$port" "$uuid" "$is_info_net")
            [[ $net == "http" ]] && {
                is_info_net=tcp
                is_type=http
                is_tcp_http=1
                is_info_show+=(5)
                is_info_str=("$is_protocol" "$is_addr" "$port" "$uuid" tcp http)
            }
            [[ $net == "quic" ]] && {
                is_insecure=1
                is_info_show+=(8 9 20)
                is_info_str+=(tls h3 true)
            }
            if [[ $is_protocol == 'vmess' ]]; then
                is_vmess_url=$(jq -cn --arg ps "AiMi-${is_info_net}-$is_addr" --arg add "$is_addr" --arg port "$port" --arg id "$uuid" --arg net "$is_info_net" --arg type "$is_type" '{v:"2",ps:$ps,add:$add,port:$port,id:$id,aid:"0",net:$net,type:$type} + (if $net == "quic" then {tls:"tls",alpn:"h3"} else {} end)')
                is_url=vmess://$(printf %s "$is_vmess_url" | base64 -w 0)
            else
                # 无 host 的非 VMess (如 VLESS-WS) 不能套 VMess 链接, 按自身协议拼
                is_url="$is_protocol://$(url_encode "$uuid")@$(url_addr "$is_addr"):$port?encryption=none&security=$([[ $net == 'quic' ]] && echo tls || echo none)&type=$is_info_net"
                [[ $path ]] && is_url+="&path=$(url_encode "$path")"
                [[ $net == 'quic' ]] && is_url+="&alpn=h3&allowInsecure=1"
                is_url+="#AiMi-$net-$is_addr"
            fi
        fi
}
info_ss() {
        is_can_change=(0 1 4 6)
        is_info_show=(0 1 2 10 11)
        if [[ $ss_method == 2022-* ]]; then
            # SIP002: 2022 方法 userinfo 不许 Base64, 明文 percent-encode
            is_url="ss://$(url_encode "$ss_method"):$(url_encode "$ss_password")@$(url_addr "$is_addr"):${port}#AiMi-$net-${is_addr}"
        else
            is_url="ss://$(printf %s "${ss_method}:${ss_password}" | base64 -w 0 | tr '+/' '-_' | tr -d '=')@$(url_addr "$is_addr"):${port}#AiMi-$net-${is_addr}"
        fi
        is_info_str=("$is_protocol" "$is_addr" "$port" "$ss_password" "$ss_method")
}
info_trojan() {
        is_insecure=1
        is_can_change=(0 1 4)
        is_info_show=(0 1 2 10 4 8 20)
        is_url="$is_protocol://$(url_encode "$password")@$(url_addr "$is_addr"):$port?type=tcp&security=tls&allowInsecure=1#AiMi-$net-$is_addr"
        is_info_str=("$is_protocol" "$is_addr" "$port" "$password" tcp tls true)
        [[ $is_trusted_cert ]] && {
            unset is_insecure
            array_del_pair is_info_show is_info_str 20
            is_url=${is_url/&allowInsecure=1/}
        }
}
info_hy() {
        is_insecure=1
        is_can_change=(0 1 4)
        is_info_show=(0 1 2 10 8 9 20)
        # 官方 URI: hysteria2://auth@host:port/?sni=..&insecure=1 (无 alpn 参数)
        is_url="$is_protocol://$(url_encode "$password")@$(url_addr "$is_addr"):$port/"
        is_hy_query=
        [[ $is_addr =~ [A-Za-z] && $is_addr != *:* ]] && is_hy_query="sni=$(url_encode "$is_addr")"
        [[ ! $is_trusted_cert ]] && is_hy_query="${is_hy_query:+$is_hy_query&}insecure=1"
        [[ $is_hy_query ]] && is_url+="?$is_hy_query"
        is_url+="#AiMi-$net-$is_addr"
        unset is_hy_query
        is_info_str=("$is_protocol" "$is_addr" "$port" "$password" tls h3 true)
        [[ $is_trusted_cert ]] && {
            unset is_insecure
            array_del_pair is_info_show is_info_str 20
        }
}
info_tuic() {
        is_insecure=1
        is_can_change=(0 1 4 5)
        is_info_show=(0 1 2 3 10 8 9 20 21)
        is_url="$is_protocol://$(url_encode "$uuid"):$(url_encode "$password")@$(url_addr "$is_addr"):$port?alpn=h3&allow_insecure=1&congestion_control=bbr#AiMi-$net-$is_addr"
        is_info_str=("$is_protocol" "$is_addr" "$port" "$uuid" "$password" tls h3 true bbr)
        [[ $is_trusted_cert ]] && {
            unset is_insecure
            array_del_pair is_info_show is_info_str 20
            is_url=${is_url/&allow_insecure=1/}
        }
}
info_reality() {
        is_color=41
        is_can_change=(0 1 5 9 10)
        is_info_show=(0 1 2 3 15 4 8 16 17 18)
        is_flow=xtls-rprx-vision
        is_net_type=tcp
        [[ $net_type =~ "http" || ${is_new_protocol,,} =~ "http" ]] && {
            is_flow=
            is_net_type=h2
            array_del is_info_show 15
        }
        if [[ $is_flow ]]; then
            is_info_str=("$is_protocol" "$is_addr" "$port" "$uuid" "$is_flow" "$is_net_type" reality "$is_servername" chrome "$is_public_key")
        else
            is_info_str=("$is_protocol" "$is_addr" "$port" "$uuid" "$is_net_type" reality "$is_servername" chrome "$is_public_key")
        fi
        is_url="$is_protocol://$(url_encode "$uuid")@$(url_addr "$is_addr"):$port?encryption=none&security=reality"
        [[ $is_flow ]] && is_url+="&flow=$is_flow"
        is_url+="&type=$is_net_type&sni=$(url_encode "$is_servername")&pbk=$(url_encode "$is_public_key")&fp=chrome#AiMi-$net-$is_addr"
        if [[ ! $is_public_key ]]; then
            # 配置里没有 public_key_* 出站 (手动改过/旧文件损坏): pbk 为空的链接连不上,
            # 不展示坏链接, 提示换一对密钥 (私钥无法反推公钥, fix 也补不回来)
            is_url=
            is_no_url_tips="配置里找不到 Reality 公钥 (public_key_* 出站), 无法生成可用链接. 请执行: $is_sh_name change $is_config_name key auto 换一对新密钥."
        fi
}
info_direct() {
        is_can_change=(0 1 7 8)
        is_info_show=(0 1 2 13 14)
        is_info_str=("$is_protocol" "$is_addr" "$port" "$door_addr" "$door_port")
}
info_socks() {
        is_can_change=(0 1 12 4)
        is_info_show=(0 1 2 19 10)
        is_info_str=("$is_protocol" "$is_addr" "$port" "$is_socks_user" "$is_socks_pass")
        is_url="socks://$(printf %s "${is_socks_user}:${is_socks_pass}" | base64 -w 0 | tr '+/' '-_' | tr -d '=')@$(url_addr "$is_addr"):${port}#AiMi-$net-${is_addr}"
}
info_anytls() {
        is_insecure=1
        is_can_change=(0 1 4)
        is_info_show=(0 1 2 10 4 8 20)
        is_url="$is_protocol://$(url_encode "$password")@$(url_addr "$is_addr"):$port?sni=$(url_encode "$is_addr")&insecure=1#AiMi-$net-$is_addr"
        is_info_str=("$is_protocol" "$is_addr" "$port" "$password" tcp tls true)
        [[ $is_trusted_cert ]] && {
            unset is_insecure
            array_del_pair is_info_show is_info_str 20
            is_url=${is_url/&insecure=1/}
        }
}
info_snell() {
        is_can_change=(0 1 4)
        is_info_show=(0 1 2 22 10)
        is_info_str=("$is_protocol" "$is_addr" "$port" "$is_ver" "$password")
        is_no_url_tips="Snell 没有标准分享链接, 请在客户端手动填写: 地址/端口/PSK/版本."
}
info_shadowtls() {
        if [[ $is_ver == 1 ]]; then
            # v1 无密码, 不展示随机生成的假密码, 也不提供改密码
            is_can_change=(0 1)
            is_info_show=(0 1 2 22 6)
            is_info_str=("$is_protocol" "$is_addr" "$port" "$is_ver" "$is_handshake")
        else
            is_can_change=(0 1 4)
            is_info_show=(0 1 2 22 6 10)
            is_info_str=("$is_protocol" "$is_addr" "$port" "$is_ver" "$is_handshake" "$password")
        fi
        if [[ $is_stls_inner_method && $is_stls_inner_password ]]; then
            is_no_url_tips="ShadowTLS 内层 Shadowsocks: 加密方式 $is_stls_inner_method, 密码 $is_stls_inner_password (客户端用 Shadowsocks 出站 detour 到 ShadowTLS 出站, 或用 $is_sh_name client 命令生成客户端配置)."
        elif [[ $is_stls_detour ]]; then
            is_no_url_tips="ShadowTLS 已手动 detour 到 ($is_stls_detour), 客户端需与内层协议链式使用, 无法生成单一 URL."
        else
            is_no_url_tips="ShadowTLS 需要与内层协议链式使用, 无法生成单一 URL (执行 fix 可自动补内层 Shadowsocks)."
        fi
}
info_naive() {
        is_can_change=(0 1 12 4)
        is_info_show=(0 1 2 19 10 8 20)
        is_url="naive+https://$(url_encode "$is_socks_user"):$(url_encode "$is_socks_pass")@$(url_addr "$is_addr"):$port#AiMi-$net-$is_addr"
        is_info_str=("$is_protocol" "$is_addr" "$port" "$is_socks_user" "$is_socks_pass" tls true)
        [[ $is_trusted_cert ]] && {
            array_del_pair is_info_show is_info_str 20
        }
        is_naive_tips=1
}
info() {
    # 先清上一个节点的展示状态, 否则无 URL 的协议会显示上一个节点的链接
    unset is_url is_insecure is_no_url_tips is_naive_tips is_tcp_http is_flow is_can_change is_info_show is_info_str is_vmess_url
    # 带参数时强制加载该文件; 无参数时用刚添加节点的当前状态
    if [[ $1 || ! $is_protocol ]]; then
        get info "$1"
    fi
    is_trusted_cert=
    cert_is_trusted && is_trusted_cert=1
    is_color=44
    case $net in
    ws | tcp | h2 | quic | http*)
        info_transport
        ;;
    ss)
        info_ss
        ;;
    trojan)
        info_trojan
        ;;
    hy*)
        info_hy
        ;;
    tuic)
        info_tuic
        ;;
    reality)
        info_reality
        ;;
    direct)
        info_direct
        ;;
    socks | mixed)
        info_socks
        ;;
    anytls)
        info_anytls
        ;;
    snell)
        info_snell
        ;;
    shadowtls)
        info_shadowtls
        ;;
    naive)
        info_naive
        ;;
    esac
    [[ $is_dont_show_info || $is_gen || $is_dont_auto_exit || $is_fix_all ]] && return
    msg "-------------- $is_config_name -------------"
    for ((i = 0; i < ${#is_info_show[@]}; i++)); do
        a=${info_list[${is_info_show[$i]}]}
        if [[ ${#a} -eq 11 || ${#a} -ge 13 ]]; then
            tt='\t'
        else
            tt='\t\t'
        fi
        msg "$a $tt= \e[${is_color}m${is_info_str[$i]}\e[0m"
    done
    is_relay_server=$(jq -r '[.outbounds[]? | select((.tag // "") | startswith("relay-"))][0].server // empty' "$is_conf_dir/$is_config_name" 2>/dev/null)
    if [[ $is_relay_server ]]; then
        is_relay_server_port=$(jq -r '[.outbounds[]? | select((.tag // "") | startswith("relay-"))][0].server_port' "$is_conf_dir/$is_config_name")
        is_relay_server_password=$(jq -r '[.outbounds[]? | select((.tag // "") | startswith("relay-"))][0] | .password // .uuid // empty' "$is_conf_dir/$is_config_name")
        is_relay_type=$(jq -r '[.outbounds[]? | select((.tag // "") | startswith("relay-"))][0].type // empty' "$is_conf_dir/$is_config_name")
        is_relay_method=$(jq -r '[.outbounds[]? | select((.tag // "") | startswith("relay-"))][0].method // empty' "$is_conf_dir/$is_config_name")
        msg "------------- 中转 (Relay) -------------"
        is_relay_show=("0:$is_relay_type" "13:$is_relay_server" "14:$is_relay_server_port" "10:$is_relay_server_password")
        [[ $is_relay_method ]] && is_relay_show+=("11:$is_relay_method")
        for v in "${is_relay_show[@]}"; do
            idx=${v%%:*}
            val=${v#*:}
            a=${info_list[$idx]}
            if [[ ${#a} -eq 11 || ${#a} -ge 13 ]]; then
                tt='\t'
            else
                tt='\t\t'
            fi
            msg "$a $tt= \e[${is_color}m$val\e[0m"
        done
        unset is_relay_server is_relay_server_port is_relay_server_password is_relay_type is_relay_method is_relay_show
    fi
    if [[ $is_new_install ]]; then
        warn "首次安装自己看着办"
    fi
    if [[ $is_url ]]; then
        msg "------------- ${info_list[12]} -------------"
        msg "分享链接："
        printf '\e[4;%sm%s\e[0m\n' "$is_color" "$is_url"
        [[ $is_insecure ]] && {
            warn "某些客户端如(V2rayN 等)导入URL需手动将: 跳过证书验证(allowInsecure) 设置为 true, 或打开: 允许不安全的连接"
        }
    fi
    [[ $is_no_url_tips ]] && warn "$is_no_url_tips"
    if [[ $is_trusted_cert && -f $is_tls_cer ]]; then
        is_tmp_cert_end=$(openssl x509 -in "$is_tls_cer" -noout -enddate 2>/dev/null | sed 's/notAfter=//')
        msg "证书 (certificate) \t= $(_green 受信任) $is_tls_cer${is_tmp_cert_end:+ (到期: $is_tmp_cert_end)}"
    fi
    [[ $is_naive_tips && ! $is_trusted_cert ]] && {
        warn "Naive 需要受信任的证书, 当前只有自签名证书 ($is_tls_cer).\n\n可在添加时附带域名自动申请 (Caddy), 例如:\n  $is_sh_name add naive [port] [username] [password] [domain]"
    }
    if [[ $is_no_auto_tls ]]; then
        msg "------------- no-auto-tls INFO -------------"
        msg "端口(port): $port"
        msg "路径(path): $path"
        msg "\e[41m帮助(help)\e[0m: $(msg_ul https://github.com/QDwbd)"
    fi
    footer_msg
}
footer_msg() {
    refresh_status
    [[ $is_core_stop && ! $is_new_json ]] && warn "$is_core_name 当前处于停止状态."
    [[ $is_caddy_stop && $host ]] && warn "Caddy 当前处于停止状态."
    msg "----------纯净无广告----------"
}
url_show() {
    is_dont_show_info=1
    info "$2"
    [[ ! $is_url ]] && err "($is_config_name) 无法生成 URL 链接."
    msg "\n------------- $is_config_name & URL 链接 -------------"
    msg "\n分享链接："
    printf '\e[%sm%s\e[0m\n\n' "$is_color" "$is_url"
    footer_msg
}
update() {
    # 上次更新留下的目标版本不能串到这次: 否则菜单里第二次更新会拿旧版本号
    # 当自定义版本, 不再查最新版
    unset is_new_ver latest_ver is_actual_ver is_update_name is_show_name is_run_ver is_update_repo
    case $1 in
    1 | core | $is_core)
        is_update_name=core
        is_show_name=$is_core_name
        is_run_ver=v${is_core_ver##* }
        is_update_repo=$is_core_repo
        ;;
    2 | sh)
        is_update_name=sh
        is_show_name="$is_sh_name 脚本"
        is_run_ver=$is_sh_ver
        is_update_repo=$is_sh_repo
        ;;
    3 | caddy)
        [[ ! $is_caddy ]] && err "不支持更新 Caddy."
        is_update_name=caddy
        is_show_name="Caddy"
        is_run_ver=$is_caddy_ver
        is_update_repo=$is_caddy_repo
        ;;
    *)
        err "无法识别 ($1), 请使用: $is_sh_name update [core | sh | caddy] [ver]"
        ;;
    esac
    if [[ $2 ]]; then
        is_new_ver=v${2#v}
        [[ $is_new_ver =~ ^v[0-9]+\.[0-9]+\.[0-9]+([-.][0-9A-Za-z.-]+)?$ ]] || err "版本号格式不正确: $2, 例如: v1.13.0"
    fi
    [[ $is_run_ver == $is_new_ver ]] && {
        msg "\n自定义版本和当前 $is_show_name 版本一样, 无需更新.\n"
        return
    }
    load download.sh
    if [[ $is_new_ver ]]; then
        msg "\n使用自定义版本更新 $is_show_name: $(_green $is_new_ver)\n"
    else
        get_latest_version $is_update_name
        [[ $is_run_ver == $latest_ver ]] && {
            msg "\n$is_show_name 当前已经是最新版本了.\n"
            return
        }
        msg "\n发现 $is_show_name 新版本: $(_green $latest_ver)\n"
        is_new_ver=$latest_ver
    fi
    download $is_update_name $is_new_ver
    if [[ $is_update_name == 'sh' ]]; then
        # 脚本更新后当前进程仍是旧版，读新文件的版本号
        is_actual_ver=$(grep -o 'is_sh_ver=[^ ]*' $is_sh_dir/$is_sh_name.sh 2>/dev/null | head -n1 | cut -d= -f2)
        [[ $is_actual_ver ]] || is_actual_ver=$is_new_ver
        msg "更新成功, 当前 $is_show_name 版本: $(_green $is_actual_ver)（下次运行生效）\n"
    else
        is_run_fail=
        if [[ $is_update_name == 'core' ]]; then
            # 新核心可能已移除旧 DNS 格式: 重启前先迁移 config.json, 迁不了就不重启旧进程
            refresh_core_version
            if [[ $is_new_dns && -f $is_config_json ]] && jq -e . "$is_config_json" >/dev/null 2>&1; then
                is_migrated_json=$(migrate_legacy_dns_json "$(cat "$is_config_json")")
                if [[ $? != 0 || ! $is_migrated_json ]]; then
                    warn "旧格式 DNS 无法自动迁移, 已跳过重启, 请手动改 $is_config_json 后再重启."
                    is_run_fail=core
                elif [[ $(jq -c . <<<"$is_migrated_json") != $(jq -c . "$is_config_json") ]]; then
                    if write_json_file "$is_config_json" "$is_migrated_json"; then
                        msg "已把旧格式 DNS 迁移到新格式."
                    else
                        warn "DNS 迁移写入失败, 已跳过重启, 原配置未改动."
                        is_run_fail=core
                    fi
                fi
            fi
        fi
        [[ ! $is_run_fail ]] && manage restart $is_update_name
        # 取实际装上的版本（不是目标版本号）
        if [[ $is_update_name == 'core' ]]; then
            is_actual_ver=v$($is_core_bin version 2>/dev/null | head -n1 | grep -E -o '[0-9]+\.[0-9]+\.[0-9]+[^ ]*' | head -n1)
        else
            is_actual_ver=$($is_caddy_bin version 2>/dev/null | head -n1 | cut -d " " -f1)
        fi
        [[ $is_actual_ver ]] || is_actual_ver=$is_new_ver
        if [[ ! $is_run_fail ]]; then
            msg "更新成功, 当前 $is_show_name 版本: $(_green $is_actual_ver)\n"
        else
            warn "更新已安装（$is_actual_ver），但 $is_show_name 未能正常启动，请手动检查."
        fi
    fi
    msg "$(_green 请查看更新说明: https://github.com/$is_update_repo/releases/tag/$is_new_ver)\n"
}
is_main_menu() {
    while :; do
        # 菜单操作在子shell里跑 (见下), 子shell里装好的 Caddy/更新完的核心版本/
        # 改过的 Caddy 端口父shell感知不到, 每轮重新探测一遍
        if [[ ! $is_caddy && -x $is_caddy_bin && -f /lib/systemd/system/caddy.service ]]; then
            is_caddy=1
        fi
        if [[ $is_caddy && -f $is_caddyfile ]]; then
            is_tmp_http_port=$(grep -E '^ {2,}http_port|^http_port' "$is_caddyfile" | grep -E -o '[0-9]+' | head -n1)
            is_tmp_https_port=$(grep -E '^ {2,}https_port|^https_port' "$is_caddyfile" | grep -E -o '[0-9]+' | head -n1)
            [[ $is_tmp_http_port ]] && is_default_http_port=$is_tmp_http_port
            [[ $is_tmp_https_port ]] && is_default_https_port=$is_tmp_https_port
            unset is_tmp_http_port is_tmp_https_port
        fi
        refresh_core_version
        # 脚本/Caddy 在子shell里更新后父shell版本号是旧的, 每轮刷新
        is_tmp_sh_ver=$(grep -o 'is_sh_ver=[^ ]*' $is_sh_dir/$is_sh_name.sh 2>/dev/null | head -n1 | cut -d= -f2)
        [[ $is_tmp_sh_ver ]] && is_sh_ver=$is_tmp_sh_ver
        unset is_tmp_sh_ver
        [[ $is_caddy && -x $is_caddy_bin ]] && is_caddy_ver=$($is_caddy_bin version 2>/dev/null | head -n1 | cut -d " " -f1)
        refresh_status
        msg "\n------------- $is_sh_name script $is_sh_ver by $author -------------"
        msg "$is_core_name $is_core_ver: $is_core_status"
        is_main_start=1
        # 每轮菜单先清掉上一轮操作留下的单节点状态, 避免串到下一个操作
        reset_node_state
        ask mainmenu
        # 操作放子shell: err 的 exit 只退出子shell, 操作失败回菜单, 不退出整个脚本;
        # 单节点状态也不会串到下一轮. 命令行模式不走这里, err 保持直接退出.
        # 卸载/重装做完本来就要退出脚本, 不放子shell.
        case $REPLY in
        1)
            ( add )
            ;;
        2)
            ( add_relay )
            ;;
        3)
            ( change )
            ;;
        4)
            ( info )
            ;;
        5)
            ( del )
            ;;
        6)
            is_allow_back=1
            ask list is_do_manage "启动 停止 重启"
            [[ $REPLY != '0' ]] && ( manage "$REPLY" ) && msg "\n管理状态执行: $(_green $is_do_manage)\n"
            ;;
        7)
            is_tmp_list=("更新$is_core_name" "更新脚本")
            [[ $is_caddy ]] && is_tmp_list+=("更新Caddy")
            is_allow_back=1
            ask list is_do_update null "\n请选择更新:\n"
            [[ $REPLY != '0' ]] && ( update "$REPLY" )
            ;;
        8)
            uninstall && exit
            ;;
        9)
            msg
            ( load help.sh; show_help )
            ;;
        10)
            is_allow_back=1
            ask list is_do_other "启用BBR 查看日志 测试运行 重装脚本 设置DNS"
            case $REPLY in
            1)
                ( load bbr.sh; _try_enable_bbr )
                ;;
            2)
                ( get log )
                ;;
            3)
                ( get test-run )
                ;;
            4)
                get reinstall && exit
                ;;
            5)
                ( load dns.sh; dns_set )
                ;;
            esac
            ;;
        11)
            ( load help.sh; about )
            ;;
        esac
    done
}
main() {
    # 管理类命令要写 /etc 与 systemctl, 非 root 直接报错; 只读命令放行
    case $1 in
    h | help | --help | v | ver | version | s | status | ip | gen | ssss | ss2022 | pbk | generate | check | format | completion) ;;
    *) [[ $EUID -ne 0 ]] && err "请使用 root 运行: sudo $is_sh_name ${1:-main}" ;;
    esac
    # 写操作加互斥锁 (含菜单与快捷更改命令), 只读命令 (info/url/status/help/gen 等) 不锁
    case $1 in
    main | a | add | no-auto-tls | relay | c | config | change | d | del | rm | dd | ddel | fix | fix-all | cert | fix-config.json | fix-caddyfile | u | up | update | U | update.sh | un | uninstall | dns | bbr | start | stop | r | restart | t | test | reinstall | full | new | port | host | path | pass | passwd | password | id | uuid | ssm | method | ss-method | ss_method | dda | door-addr | door_addr | ddp | door-port | door_port | key | publickey | privatekey | sni | servername | servernames | web | proxy-site | user | username)
        acquire_lock
        ;;
    esac
    case $1 in
    a | add | gen | no-auto-tls)
        [[ $1 == 'gen' ]] && is_gen=1
        [[ $1 == 'no-auto-tls' ]] && is_no_auto_tls=1
        add "${@:2}"
        ;;
    relay)
        add_relay "${@:2}"
        ;;
    geoip | geosite)
        err "sing-box 新版已移除 $1 命令, 请改用 rule-set (或 $is_sh_name bin $1 查看核心实际支持情况)."
        ;;
    bin | pbk | check | completion | format | generate | merge | rule-set | run | tools)
        is_run_command=$1
        if [[ $1 == 'bin' ]]; then
            "$is_core_bin" "${@:2}"
        else
            [[ $is_run_command == 'pbk' ]] && is_run_command="generate reality-keypair"
            # $is_run_command 可能是两个词 (generate reality-keypair), 不能加引号
            "$is_core_bin" $is_run_command "${@:2}"
        fi
        ;;
    bbr)
        load bbr.sh
        _try_enable_bbr
        ;;
    c | config | change)
        change "${@:2}"
        ;;
    cert)
        [[ $3 ]] && warn "多余参数已忽略: ${*:3}"
        get cert "$2"
        ;;
    client)
        [[ $3 ]] && warn "多余参数已忽略: ${*:3}"
        create client "$2"
        ;;
    d | del | rm)
        [[ $3 ]] && warn "多余参数已忽略: ${*:3} (删多个请用 ddel)"
        del "$2"
        ;;
    dd | ddel | fix | fix-all)
        case $1 in
        fix)
            [[ $2 ]] && {
                change "$2" full
            } || {
                is_change_id=full && change
            }
            return
            ;;
        fix-all)
            is_no_restart=1
            msg
            readarray -d '' -t is_fix_list < <(find "$is_conf_dir" -maxdepth 1 -type f -name '*.json' ! -name '*dynamic-port-*-link*' -printf '%f\0')
            # 公网 IP 只查一次, 子shell 继承 $ip, 不再每节点重查;
            # 查不到不拦 fix-all (子shell 里会按原逻辑再试)
            if [[ ! $ip && ${#is_fix_list[@]} -gt 0 ]]; then
                ip=$( (get_ip >/dev/null 2>&1; printf %s "$ip") )
                [[ ! $ip ]] && unset ip
            fi
            is_fix_ok=0
            is_fix_fail=0
            for v in "${is_fix_list[@]}"; do
                msg "fix: $v"
                # 每个节点在子shell 里修: err 直接退出子shell跳过该节点 (不再带着旧状态继续写坏文件),
                # 状态也不会串到下一个节点; 原文件由原子写+备份保护.
                if ( unset is_dont_auto_exit; reset_node_state; is_no_restart=1; is_fix_all=1; change "$v" full ); then
                    ((is_fix_ok++))
                else
                    ((is_fix_fail++))
                    warn "fix 失败, 已跳过: $v"
                fi
            done
            _green "\nfix 完成: 成功 $is_fix_ok, 失败 $is_fix_fail.\n"
            ;;
        *)
            [[ ! $2 ]] && err "无法找到需要删除的参数, 请使用: $is_sh_name ddel [配置名...]"
            is_dont_auto_exit=1
            is_no_restart=1
            is_ddel_ok=0
            is_ddel_fail=0
            is_ddel_caddy=
            for v in "${@:2}"; do
                unset is_config_file
                if del "$v"; then
                    ((is_ddel_ok++))
                    [[ $is_del_host ]] && is_ddel_caddy=1
                else
                    ((is_ddel_fail++))
                fi
            done
            [[ $is_ddel_fail -gt 0 ]] && warn "ddel 完成: 成功 $is_ddel_ok, 失败 $is_ddel_fail."
            ;;
        esac
        is_dont_auto_exit=
        is_no_restart=
        # ddel 一个都没删掉就不重启服务, 也不能报成功
        if [[ $1 == 'fix-all' || ${is_ddel_ok:-0} -gt 0 ]]; then
            manage restart
            # fix-all 期间 is_no_restart=1, Caddy 站点文件改了但没重启,
            # 结束时有站点配置就重启 Caddy 加载新站点
            if [[ $is_del_host || $is_ddel_caddy ]] || { [[ $1 == 'fix-all' && ${is_fix_ok:-0} -gt 0 && $is_caddy ]] && ls "$is_caddy_conf"/*.conf >/dev/null 2>&1; }; then
                manage restart caddy
            fi
        fi
        [[ ${is_fix_fail:-0} -gt 0 || ${is_ddel_fail:-0} -gt 0 ]] && return 1
        return 0
        ;;
    dns)
        load dns.sh
        dns_set "${@:2}"
        ;;
    debug)
        is_debug=1
        get info "$2"
        warn "如果需要复制; 请把 *uuid, *password, *host, *key 的值改写, 以避免泄露."
        ;;
    fix-config.json)
        create config.json
        ;;
    fix-caddyfile)
        if [[ $is_caddy ]]; then
            load caddy.sh
            caddy_config new || err "重建 Caddyfile 失败, 已保留原配置."
            manage restart caddy
            _green "\nfix 完成.\n"
        else
            err "无法执行此操作"
        fi
        ;;
    i | info)
        [[ $3 ]] && warn "多余参数已忽略: ${*:3}"
        info "$2"
        ;;
    ip)
        get_ip
        msg "$ip"
        ;;
    log | logerr)
        get "$@"
        ;;
    url)
        url_show "$@"
        ;;
    un | uninstall)
        uninstall
        ;;
    u | up | update | U | update.sh)
        [[ $4 ]] && warn "多余参数已忽略: ${*:4}"
        is_update_name=$2
        is_update_ver=$3
        [[ ! $is_update_name ]] && is_update_name=core
        [[ $1 == 'U' || $1 == 'update.sh' ]] && {
            is_update_name=sh
            is_update_ver=
        }
        update "$is_update_name" "$is_update_ver"
        ;;
    ssss | ss2022)
        get "$@"
        ;;
    s | status)
        refresh_status
        msg "\n$is_core_name $is_core_ver: $is_core_status\n"
        [[ $is_caddy ]] && msg "Caddy $is_caddy_ver: $is_caddy_status\n"
        ;;
    start | stop | r | restart)
        [[ $2 && $2 != 'caddy' ]] && err "无法识别 ($2), 请使用: $is_sh_name $1 [caddy]"
        manage "$1" "$2"
        ;;
    t | test)
        get test-run
        ;;
    reinstall)
        get "$1"
        ;;
    get-port)
        get_port
        msg $tmp_port
        ;;
    main)
        is_main_menu
        ;;
    v | ver | version)
        [[ $is_caddy_ver ]] && is_caddy_ver="/ $(_blue Caddy $is_caddy_ver)"
        msg "\n$(_green $is_core_name $is_core_ver) / $(_cyan $is_sh_name script $is_sh_ver) $is_caddy_ver\n"
        ;;
    h | help | --help)
        load help.sh
        show_help "${@:2}"
        ;;
    *)
        is_try_change=1
        change test "$1"
        if [[ $is_change_id ]]; then
            unset is_try_change
            [[ $2 ]] && {
                change "$2" "$1" "${@:3}"
            } || {
                change
            }
        else
            err "无法识别 ($1), 获取帮助请使用: $is_sh_name help"
        fi
        ;;
    esac
}