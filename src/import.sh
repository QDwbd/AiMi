is_xray_sh=/etc/xray/sh/src/core.sh
is_v2ray_sh=/etc/v2ray/sh/src/core.sh
is_xray_conf=/etc/xray/conf
is_v2ray_conf=/etc/v2ray/conf
in_conf() {
    is_add_ok=
    is_not_in_conf=
    is_tips_msg=
    is_import_ok_count=0
    local is_inbounds_count is_inbound_idx
    is_inbounds_count=$(jq -r '.inbounds | length' "$1")
    [[ $? != 0 || ! $is_inbounds_count || $is_inbounds_count -eq 0 ]] && warn "无法读取此文件: $1" && return
    is_up_var_set=(null is_protocol port uuid trojan_password ss_method ss_password door_port door_addr is_socks_user is_socks_pass net is_reality net_type ws_path ws_host h2_path h2_host is_servername is_public_key is_private_key)
    for ((is_inbound_idx = 0; is_inbound_idx < is_inbounds_count; is_inbound_idx++)); do
        is_conf_args=$(jq ".inbounds[$is_inbound_idx]|.protocol,.port,(.settings|(.clients[0]|.id,.password),.method,.password,.port,.address,(.accounts[0]|.user,.pass)),(.streamSettings|.network,.security,.tcpSettings.header.type,(.wsSettings|.path,.headers.Host),(.httpSettings|.path,.host[0]),(.realitySettings|.serverNames[0],.publicKey,.privateKey))" "$1")
        [[ $? != 0 ]] && warn "无法读取此文件: $1" && continue
        unset "${is_up_var_set[@]}" path host tmp_tlsport is_tips_msg is_add_ok
        i=0
        mapfile -t is_conf_values < <(sed 's/""/null/g;s/"//g' <<<"$is_conf_args")
        for v in "${is_conf_values[@]}"; do
            ((i++))
            export ${is_up_var_set[$i]}="${v}"
        done
        for v in ${is_up_var_set[@]}; do
            [[ ${!v} == 'null' ]] && unset $v
        done
        path="${ws_path}${h2_path}"
        host="${ws_host}${h2_host}"
        [[ ! $uuid ]] && uuid=$trojan_password
        if [[ $host ]]; then
            if [[ $is_caddy && -f $is_caddy_conf/$host.conf ]]; then
                tmp_tlsport=$(egrep -o "$host:[1-9][0-9]?+" $is_caddy_conf/$host.conf | sed s/.*://)
            fi
            [[ $tmp_tlsport ]] && https_port=$tmp_tlsport
            add $is_protocol-$net-tls && is_add_ok=1 && is_import_tls=1
        else
            case $is_protocol in
            vmess | vless)
                [[ $net_type == "http" ]] && {
                    net=http
                    is_tips_msg="新配置文件名: (VMess-HTTP-$port.json)"
                }
                [[ $is_reality == "reality" ]] && net=reality
                add $net && is_add_ok=1
                ;;
            dokodemo-door)
                add door && is_add_ok=1
                is_tips_msg="新配置文件名: (Direct-$port.json)"
                ;;
            *socks*)
                add $is_protocol && is_add_ok=1
                ;;
            *)
                is_not_in_conf=1
                msg "不支持导入 $1"
                ;;
            esac
        fi
        [[ $is_add_ok ]] && is_import_ok_count=$((is_import_ok_count + 1))
    done
    if [[ $is_import_ok_count -eq $is_inbounds_count && $is_import_ok_count -gt 0 ]]; then
        msg "导入: $1 $is_tips_msg" && rm $1
    elif [[ $is_import_ok_count -gt 0 ]]; then
        warn "部分导入失败，已保留源文件: $1"
    elif [[ ! $is_not_in_conf ]]; then
        warn "导入失败，已保留源文件: $1"
    fi
}
is_change=1
is_dont_auto_exit=1
is_dont_test_host=1
is_list=()
is_skip_list=()
is_xray_in=
is_v2ray_in=
is_import_tls=
if [[ -f $is_xray_sh && -d $is_xray_conf ]]; then
    readarray -d '' -t is_xray_list < <(find "$is_xray_conf" -maxdepth 1 -type f -name '*.json' ! -iname '*kcp*' ! -iname '*grpc*' ! -iname '*dynamic*' ! -iname '*quic*' -print0)
    readarray -d '' -t is_xray_skip < <(find "$is_xray_conf" -maxdepth 1 -type f -name '*.json' \( -iname '*kcp*' -o -iname '*grpc*' -o -iname '*dynamic*' -o -iname '*quic*' \) -print0)
    [[ ${#is_xray_list[@]} -gt 0 ]] && is_xray_in=1
    is_list+=("${is_xray_list[@]}")
    is_skip_list+=("${is_xray_skip[@]}")
fi
if [[ -f $is_v2ray_sh && -d $is_v2ray_conf ]]; then
    readarray -d '' -t is_v2ray_list < <(find "$is_v2ray_conf" -maxdepth 1 -type f -name '*.json' ! -iname '*kcp*' ! -iname '*grpc*' ! -iname '*dynamic*' ! -iname '*quic*' -print0)
    readarray -d '' -t is_v2ray_skip < <(find "$is_v2ray_conf" -maxdepth 1 -type f -name '*.json' \( -iname '*kcp*' -o -iname '*grpc*' -o -iname '*dynamic*' -o -iname '*quic*' \) -print0)
    [[ ${#is_v2ray_list[@]} -gt 0 ]] && is_v2ray_in=1
    is_list+=("${is_v2ray_list[@]}")
    is_skip_list+=("${is_v2ray_skip[@]}")
fi
[[ $is_xray_in ]] && xray stop
[[ $is_v2ray_in ]] && v2ray stop
if [[ ${is_list[@]} ]]; then
    msg "开始导入配置..."
    for i in "${is_list[@]}"; do
        in_conf "$i"
    done
    [[ ${#is_skip_list[@]} -gt 0 ]] && msg "跳过 ${#is_skip_list[@]} 个文件 (kcp/grpc/dynamic/quic 暂不支持导入): ${is_skip_list[*]}"
    is_dont_auto_exit=
    manage restart
    if [[ $(pgrep -f $is_core_bin) ]]; then
        msg "sing-box 已重启."
    else
        warn "sing-box 重启失败，请手动检查."
    fi
    [[ $is_xray_in ]] && { xray restart || warn "重启 xray 失败."; }
    [[ $is_v2ray_in ]] && { v2ray restart || warn "重启 v2ray 失败."; }
    if [[ $is_import_tls && $is_caddy ]]; then
        manage restart caddy
        [[ $(pgrep -f $is_caddy_bin) ]] || warn "Caddy 重启失败，请手动检查."
    fi
else
    err "没有找到可导入的配置..."
fi