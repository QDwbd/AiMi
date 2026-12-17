is_dns_list=(
    1.1.1.1
    8.8.8.8
    h3://dns.google/dns-query
    h3://cloudflare-dns.com/dns-query
    h3://family.cloudflare-dns.com/dns-query
    set
    none
)

dns_alias() {
    case ${1,,} in
    11 | 1111)
        echo "${is_dns_list[0]}"
        ;;
    88 | 8888)
        echo "${is_dns_list[1]}"
        ;;
    gg | google)
        echo "${is_dns_list[2]}"
        ;;
    cf | cloudflare)
        echo "${is_dns_list[3]}"
        ;;
    nosex | family)
        echo "${is_dns_list[4]}"
        ;;
    local)
        echo "local"
        ;;
    esac
}

# 逗号列表逐项展开别名 (dns set gg,cf); 无点无冒号的裸词不是别名就报错
dns_expand_list() {
    local item expanded out=
    local IFS=','
    for item in $1; do
        item=${item// /}
        [[ ! $item ]] && continue
        expanded=$(dns_alias "$item")
        if [[ $expanded ]]; then
            out+="${out:+,}$expanded"
        elif [[ $item == *.* || $item == *:* ]]; then
            out+="${out:+,}$item"
        else
            return 1
        fi
    done
    [[ $out ]] || return 1
    echo "$out"
}

dns_new_server() {
    local is_dns_addr="$1" is_dns_tag="$2" is_dns_scheme= is_dns_rest is_dns_hostpart
    [[ ${is_dns_addr,,} == 'local' ]] && { jq -cn '{type:"local",tag:"local",prefer_go:true}'; return; }
    local is_dns_server is_dns_port= is_dns_path= is_dns_type
    case $is_dns_addr in
    *://*)
        is_dns_scheme=${is_dns_addr%%://*}
        is_dns_rest=${is_dns_addr#*://}
        ;;
    *)
        is_dns_rest=$is_dns_addr
        ;;
    esac
    is_dns_hostpart=${is_dns_rest%%/*}
    [[ $is_dns_rest == */* ]] && is_dns_path="/${is_dns_rest#*/}"
    is_dns_server=$is_dns_hostpart
    if [[ $is_dns_hostpart =~ ^\[(.*)\]:([0-9]+)$ ]]; then
        is_dns_server=${BASH_REMATCH[1]}
        is_dns_port=${BASH_REMATCH[2]}
    elif [[ $is_dns_hostpart =~ ^\[(.*)\]$ ]]; then
        is_dns_server=${BASH_REMATCH[1]}
    elif [[ $is_dns_hostpart =~ ^([^:]+):([0-9]+)$ ]]; then
        is_dns_server=${BASH_REMATCH[1]}
        is_dns_port=${BASH_REMATCH[2]}
    fi
    case ${is_dns_scheme,,} in
    tcp) is_dns_type=tcp ;;
    tls) is_dns_type=tls ;;
    https) is_dns_type=https ;;
    quic) is_dns_type=quic ;;
    h3) is_dns_type=h3 ;;
    *) is_dns_type=udp ;;
    esac
    if [[ $is_dns_type == https || $is_dns_type == h3 ]] && [[ ! $is_dns_path ]]; then
        is_dns_path=/dns-query
    fi

    jq -cn \
        --arg type "$is_dns_type" \
        --arg tag "$is_dns_tag" \
        --arg server "$is_dns_server" \
        --arg path "$is_dns_path" \
        --arg port "$is_dns_port" \
        '{type:$type,tag:$tag,server:$server,domain_resolver:"local"}
         + (if $port == "" then {} else {server_port:($port | tonumber)} end)
         + (if ($type == "https" or $type == "h3") then {path:$path} else {} end)
         + (if (["tls","https","quic","h3"] | index($type)) and ($server | test("^([0-9]{1,3}\\.){3}[0-9]{1,3}$") | not) and ($server | contains(":") | not) then {tls:{server_name:$server}} else {} end)'
}
# 校验 DNS 地址：IP（v4/v6）或域名，前面可带 scheme、后面可带端口/路径。
# scheme 只认 udp/tcp/tls/https/quic/h3，路径只允许 https/h3，端口 1-65535。
is_dns_addr_valid() {
    local addr="$1" scheme= rest hostpart host port= path=
    [[ ${addr,,} == 'local' ]] && return 0
    case $addr in
    *://*)
        scheme=${addr%%://*}
        rest=${addr#*://}
        case ${scheme,,} in
        udp | tcp | tls | https | quic | h3) ;;
        *) return 1 ;;
        esac
        ;;
    *)
        rest=$addr
        ;;
    esac
    hostpart=${rest%%/*}
    [[ $rest == */* ]] && path="/${rest#*/}"
    if [[ $path ]]; then
        case ${scheme,,} in
        https | h3) ;;
        *) return 1 ;;
        esac
        [[ $path =~ ^/[A-Za-z0-9._~%/\?\&=+\;:@\!\$\(\)\*,-]*$ ]] || return 1
    fi
    host=$hostpart
    if [[ $host =~ ^\[(.*)\]:([0-9]+)$ ]]; then
        host=${BASH_REMATCH[1]}
        port=${BASH_REMATCH[2]}
    elif [[ $host =~ ^\[(.*)\]$ ]]; then
        host=${BASH_REMATCH[1]}
    elif [[ $host =~ ^([^:]+):([0-9]+)$ ]]; then
        host=${BASH_REMATCH[1]}
        port=${BASH_REMATCH[2]}
    elif [[ $host == *'['* || $host == *']'* ]]; then
        return 1
    fi
    if [[ $port ]]; then
        [[ $port =~ ^[0-9]+$ ]] && ((10#$port >= 1 && 10#$port <= 65535)) || return 1
    fi
    [[ $host ]] || return 1
    if [[ $host =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
        local IFS=.
        local -a octets=($host)
        local octet
        for octet in "${octets[@]}"; do
            ((10#$octet <= 255)) || return 1
        done
        return 0
    fi
    if [[ $host == *:* ]]; then
        # IPv6：不允许 :::、首尾单个冒号、:: 出现多次
        [[ $host == *:::* ]] && return 1
        [[ $host =~ ^:[^:] || $host =~ [^:]:$ ]] && return 1
        [[ ${host//::/} != "${host/::/}" ]] && return 1
        [[ $host =~ ^([0-9a-fA-F]{0,4}:){2,7}[0-9a-fA-F]{0,4}$ ]] && return 0
        # IPv4 嵌入式 IPv6，如 ::ffff:1.2.3.4 / 64:ff9b::1.2.3.4
        if [[ $host =~ ^([0-9a-fA-F]{0,4}:){1,6}([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
            local IFS=.
            local -a v4_octets=(${host##*:})
            local v4_octet
            for v4_octet in "${v4_octets[@]}"; do
                ((10#$v4_octet <= 255)) || return 1
            done
            return 0
        fi
        return 1
    fi
    [[ $host =~ ^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?(\.[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?)*$ ]] && return 0
    return 1
}
dns_set() {
    # 多余参数不静默忽略 (如 dns set 1.1.1.1 8.8.8.8 应写成逗号分隔)
    if [[ $# -gt 2 || ( $# -eq 2 && ${1,,} != 'set' ) ]]; then
        err "无法识别 DNS 参数: $*"
        return 1
    fi
    if [[ $1 ]]; then
        case ${1,,} in
        11 | 1111)
            is_dns_use=${is_dns_list[0]}
            ;;
        88 | 8888)
            is_dns_use=${is_dns_list[1]}
            ;;
        gg | google)
            is_dns_use=${is_dns_list[2]}
            ;;
        cf | cloudflare)
            is_dns_use=${is_dns_list[3]}
            ;;
        nosex | family)
            is_dns_use=${is_dns_list[4]}
            ;;
        set)
            if [[ $2 ]]; then
                is_dns_use=$(dns_expand_list "$2") || { err "无法识别 DNS 参数: $2"; return 1; }
            else
                ask string is_dns_use "请输入 DNS: "
                is_tmp_dns_alias=$(dns_expand_list "$is_dns_use") || { err "无法识别 DNS 参数: $is_dns_use"; return 1; }
                is_dns_use=$is_tmp_dns_alias
            fi
            ;;
        none)
            is_dns_use=none
            ;;
        *)
            err "无法识别 DNS 参数: $*"
            return 1
            ;;
        esac
    else
        is_tmp_list=("${is_dns_list[@]}")
        ask list is_dns_use null "\n请选择 DNS:\n"
        if [[ $is_dns_use == "set" ]]; then
            ask string is_dns_use "请输入 DNS: "
            is_tmp_dns_alias=$(dns_expand_list "$is_dns_use") || { err "无法识别 DNS 参数: $is_dns_use"; return 1; }
            is_dns_use=$is_tmp_dns_alias
        fi
    fi
    if [[ $is_dns_use != "none" ]]; then
        refresh_core_version
        if [[ ! $is_core_ver ]]; then
            # 版本读不到不猜: 按已有配置格式走, 看不出就报错不写
            if jq -e '[.dns.servers[]? | has("address")] | any' "$is_config_json" >/dev/null 2>&1; then
                unset is_new_dns
            elif jq -e '[.dns.servers[]? | has("type")] | any' "$is_config_json" >/dev/null 2>&1; then
                is_new_dns=1
            else
                err "无法读取 sing-box 版本, 无法确定 DNS 格式, 原配置未改动."
                return 1
            fi
        fi
    fi
    if [[ $is_dns_use == "none" ]]; then
        is_tmp_dns_json=$(jq '.dns={} | del(.route.default_domain_resolver)' "$is_config_json")
    elif [[ $is_new_dns ]]; then
        # 新版格式：自定义服务器带 tag，并设为 dns.final 与出站解析
        # (route.default_domain_resolver)，否则出站解析仍走 local；
        # 同时删掉残留的 dns.rules，避免旧规则覆盖新设置。
        is_dns_servers_json="[]"
        is_dns_count=0
        is_dns_final_tag=
        is_dns_has_local=
        IFS=',' read -ra is_dns_addrs <<<"$is_dns_use"
        for is_dns_addr in "${is_dns_addrs[@]}"; do
            is_dns_addr=${is_dns_addr// /}
            [[ ! $is_dns_addr ]] && continue
            is_dns_addr_valid "$is_dns_addr" || {
                err "DNS 地址无效: $is_dns_addr"
                return 1
            }
            is_dns_count=$((is_dns_count + 1))
            if [[ ${is_dns_addr,,} == 'local' ]]; then
                [[ $is_dns_has_local ]] && continue
                is_dns_has_local=1
                is_dns_one_json=$(dns_new_server "$is_dns_addr" "local")
                [[ $is_dns_final_tag ]] || is_dns_final_tag=local
            else
                is_dns_one_json=$(dns_new_server "$is_dns_addr" "dns-$is_dns_count")
                [[ $is_dns_final_tag ]] || is_dns_final_tag="dns-$is_dns_count"
            fi
            [[ $? != 0 || ! $is_dns_one_json ]] && {
                err "无法解析 DNS 地址: $is_dns_addr"
                return 1
            }
            is_dns_servers_json=$(jq --argjson s "$is_dns_one_json" '. + [$s]' <<<"$is_dns_servers_json")
            [[ $? != 0 || ! $is_dns_servers_json ]] && {
                err "DNS 配置生成失败，原配置未改动"
                return 1
            }
        done
        [[ $is_dns_count == 0 ]] && {
            err "DNS 地址无效: $is_dns_use"
            return 1
        }
        [[ ! $is_dns_has_local ]] && is_dns_servers_json=$(jq '. + [{type:"local",tag:"local",prefer_go:true}]' <<<"$is_dns_servers_json")
        is_tmp_dns_json=$(jq --argjson s "$is_dns_servers_json" --arg f "$is_dns_final_tag" '.dns.servers=$s | .dns.final=$f | del(.dns.rules) | .route.default_domain_resolver=$f' "$is_config_json")
    else
        # 旧版格式：final 为空时用第一个服务器，删掉残留的 final/rules
        # 与新版才有的 default_domain_resolver，避免指向不存在的 tag。
        is_dns_servers_json="[]"
        is_dns_count=0
        is_dns_has_local=
        IFS=',' read -ra is_dns_addrs <<<"$is_dns_use"
        for is_dns_addr in "${is_dns_addrs[@]}"; do
            is_dns_addr=${is_dns_addr// /}
            [[ ! $is_dns_addr ]] && continue
            is_dns_addr_valid "$is_dns_addr" || {
                err "DNS 地址无效: $is_dns_addr"
                return 1
            }
            is_dns_count=$((is_dns_count + 1))
            if [[ ${is_dns_addr,,} == 'local' ]]; then
                [[ $is_dns_has_local ]] && continue
                is_dns_has_local=1
                is_dns_servers_json=$(jq '. + [{tag:"local",address:"local"}]' <<<"$is_dns_servers_json")
            else
                is_dns_servers_json=$(jq --arg a "$is_dns_addr" '. + [{address:$a,address_resolver:"local"}]' <<<"$is_dns_servers_json")
            fi
            [[ $? != 0 || ! $is_dns_servers_json ]] && {
                err "DNS 配置生成失败，原配置未改动"
                return 1
            }
        done
        [[ $is_dns_count == 0 ]] && {
            err "DNS 地址无效: $is_dns_use"
            return 1
        }
        [[ ! $is_dns_has_local ]] && is_dns_servers_json=$(jq '. + [{tag:"local",address:"local"}]' <<<"$is_dns_servers_json")
        is_tmp_dns_json=$(jq --argjson s "$is_dns_servers_json" '.dns.servers=$s | del(.dns.final, .dns.rules, .route.default_domain_resolver)' "$is_config_json")
    fi
    [[ $? != 0 || ! $is_tmp_dns_json ]] && {
        err "DNS 配置生成失败，原配置未改动"
        return 1
    }
    # 原子写入并按实际启动方式合并校验 (core.sh 的 write_json_file)
    if ! write_json_file "$is_config_json" "$is_tmp_dns_json"; then
        err "DNS 配置写入失败，原配置未改动"
        return 1
    fi
    unset is_tmp_dns_json is_dns_servers_json is_dns_one_json is_dns_addrs is_dns_addr is_tmp_dns_alias is_dns_count is_dns_final_tag is_dns_has_local
    manage restart
    if [[ $(pgrep -f "$is_core_bin") ]]; then
        msg "\n已更新 DNS 为: $(_green "$is_dns_use")\n"
    else
        warn "DNS 已写入，但 sing-box 未能正常运行，请手动检查."
    fi
}
