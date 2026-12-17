# 域名格式校验：拒绝空格、换行、花括号、斜杠等会注入 Caddyfile 的字符
caddy_is_domain() {
    [[ $1 =~ ^[A-Za-z0-9]([A-Za-z0-9_-]*[A-Za-z0-9])?(\.[A-Za-z0-9]([A-Za-z0-9_-]*[A-Za-z0-9])?)*$ ]]
}
caddy_is_port() {
    [[ $1 =~ ^[0-9]+$ ]] && ((10#$1 >= 1 && 10#$1 <= 65535))
}
# 上游站点：域名，可带 :端口
caddy_is_upstream() {
    local is_caddy_up_host="$1" is_caddy_up_port=
    if [[ $is_caddy_up_host =~ ^(.+):([0-9]+)$ ]]; then
        is_caddy_up_host=${BASH_REMATCH[1]}
        is_caddy_up_port=${BASH_REMATCH[2]}
        caddy_is_port "$is_caddy_up_port" || return 1
    fi
    caddy_is_domain "$is_caddy_up_host"
}
caddy_config() {
    local is_caddy_target= is_caddy_backup= is_caddy_had_target= is_caddy_made_add=
    local is_caddy_validate_out= is_caddy_upstream=
    # 先校验全部拼进 Caddyfile 的变量，非法直接拒绝、不落盘
    case $1 in
    new)
        caddy_is_port "$is_http_port" && caddy_is_port "$is_https_port" || {
            err "Caddy 端口不正确: http=$is_http_port https=$is_https_port"
            return 1
        }
        [[ $is_caddy_conf == *[[:space:]{}]* || $is_caddy_dir == *[[:space:]{}]* ]] && {
            err "Caddy 目录路径不正确: $is_caddy_dir"
            return 1
        }
        is_caddy_site_file=$is_caddyfile
        is_caddy_target=$is_caddyfile
        ;;
    *ws* | *httpupgrade* | *h2*)
        caddy_is_domain "$host" || {
            err "域名格式不正确: $host"
            return 1
        }
        caddy_is_port "$port" && caddy_is_port "$is_https_port" || {
            err "端口不正确: port=$port https=$is_https_port"
            return 1
        }
        [[ ! $path || $path =~ ^/[A-Za-z0-9._~%/-]*$ ]] || {
            err "路径格式不正确: $path"
            return 1
        }
        [[ $is_caddy_conf == *[[:space:]{}]* ]] && {
            err "Caddy 目录路径不正确: $is_caddy_conf"
            return 1
        }
        is_caddy_site_file=$is_caddy_conf/${host}.conf
        is_caddy_target=$is_caddy_site_file
        ;;
    *quic*)
        warn "QUIC 传输无法由 Caddy 反代, 已跳过 Caddy 站点配置."
        return 1
        ;;
    proxy)
        caddy_is_domain "$host" || {
            err "域名格式不正确: $host"
            return 1
        }
        caddy_is_upstream "$proxy_site" || {
            err "伪装网站格式不正确: $proxy_site"
            return 1
        }
        is_caddy_site_file=$is_caddy_conf/${host}.conf
        is_caddy_target=${is_caddy_site_file}.add
        ;;
    cert)
        caddy_is_domain "$is_cert_domain" || {
            err "域名格式不正确: $is_cert_domain"
            return 1
        }
        is_caddy_site_file=$is_caddy_conf/${is_cert_domain}.conf
        # 该域名已有站点 (TLS 节点的反代或旧伪装站) 时绝不覆盖成伪装站:
        # 站点还在, 调用方随后重启 Caddy 即可触发证书申请/续期.
        if [[ -f "$is_caddy_site_file" ]] && { grep -qiF "${is_cert_domain}:" "$is_caddy_site_file" || grep -qiF "${is_cert_domain} {" "$is_caddy_site_file"; }; then
            # 节点站点 import 了 .add, 缺了 Caddy 起不来、证书也续不了, 补占位
            if grep -qF "import ${is_caddy_site_file}.add" "$is_caddy_site_file" && [[ ! -f "${is_caddy_site_file}.add" ]]; then
                echo "#" >"${is_caddy_site_file}.add" || {
                    err "无法创建 Caddy 站点附加配置: ${is_caddy_site_file}.add"
                    return 1
                }
            fi
            return 0
        fi
        # 文件非空却认不出是该域名的站点 (可能是手写配置), 不覆盖, 报错让人确认
        if [[ -s "$is_caddy_site_file" ]] && grep -q '[^[:space:]#]' "$is_caddy_site_file"; then
            err "已有 Caddy 站点配置且无法确认属于 $is_cert_domain, 未覆盖: $is_caddy_site_file"
            return 1
        fi
        caddy_is_port "$is_https_port" || {
            err "端口不正确: https=$is_https_port"
            return 1
        }
        is_caddy_upstream=${is_cert_proxy_site:-$is_random_servername}
        caddy_is_upstream "$is_caddy_upstream" || {
            err "伪装网站格式不正确: $is_caddy_upstream"
            return 1
        }
        is_caddy_site_file=$is_caddy_conf/${is_cert_domain}.conf
        is_caddy_target=$is_caddy_site_file
        ;;
    *)
        err "无法识别 Caddy 配置类型: $1"
        return 1
        ;;
    esac
    mkdir -p "$is_caddy_dir" "$is_caddy_dir/sites" "$is_caddy_conf" || {
        err "无法创建 Caddy 目录: $is_caddy_dir"
        return 1
    }
    # 先备份原文件，校验失败时恢复原站点，不删原配置
    if [[ -f "$is_caddy_target" ]]; then
        is_caddy_backup=$(mktemp "$is_caddy_target.bak.XXXXXX") && cp -p "$is_caddy_target" "$is_caddy_backup" || {
            [[ $is_caddy_backup ]] && rm -f "$is_caddy_backup"
            err "无法备份原 Caddy 配置: $is_caddy_target"
            return 1
        }
        is_caddy_had_target=1
    fi
    case $1 in
    new)
        cat >"$is_caddyfile" <<-EOF
{
  admin off
  http_port $is_http_port
  https_port $is_https_port
}
import $is_caddy_conf/*.conf
import $is_caddy_dir/sites/*.conf
EOF
        ;;
    *ws* | *httpupgrade*)
        cat >"$is_caddy_site_file" <<<"
${host}:${is_https_port} {
    reverse_proxy ${path} 127.0.0.1:${port}
    import ${is_caddy_site_file}.add
}"
        ;;
    *h2*)
        cat >"$is_caddy_site_file" <<<"
${host}:${is_https_port} {
    reverse_proxy ${path} h2c://127.0.0.1:${port}
    import ${is_caddy_site_file}.add
}"
        ;;
    proxy)
        cat >"${is_caddy_site_file}.add" <<<"
reverse_proxy https://$proxy_site {
        header_up Host {upstream_hostport}
}"
        ;;
    cert)
        cat >"$is_caddy_site_file" <<<"
${is_cert_domain}:${is_https_port} {
    reverse_proxy https://$is_caddy_upstream {
        header_up Host {upstream_hostport}
    }
}"
        ;;
    esac
    if [[ $? != 0 ]]; then
        if [[ $is_caddy_had_target ]]; then
            mv -f "$is_caddy_backup" "$is_caddy_target"
        else
            rm -f "$is_caddy_target"
        fi
        err "写入 Caddy 配置失败，已恢复原配置: $is_caddy_target"
        return 1
    fi
    if [[ $1 != "new" && $1 != "proxy" && $1 != "cert" && ! -f "${is_caddy_site_file}.add" ]]; then
        echo "#" >"${is_caddy_site_file}.add" && is_caddy_made_add=1
    fi
    if [[ -f "$is_caddyfile" && -x "$is_caddy_bin" ]]; then
        is_caddy_validate_out=$("$is_caddy_bin" validate --config "$is_caddyfile" --adapter caddyfile 2>&1)
        if [[ $? != 0 ]]; then
            if [[ $is_caddy_had_target ]]; then
                mv -f "$is_caddy_backup" "$is_caddy_target"
            else
                rm -f "$is_caddy_target"
            fi
            [[ $is_caddy_made_add ]] && rm -f "${is_caddy_site_file}.add"
            [[ $is_caddy_validate_out ]] && msg "$is_caddy_validate_out"
            if [[ $is_caddy_had_target ]]; then
                err "Caddy 配置校验失败，已恢复原配置: $is_caddy_target"
            else
                err "Caddy 配置校验失败，已删除新配置: $is_caddy_target"
            fi
            return 1
        fi
    fi
    [[ $is_caddy_backup ]] && rm -f "$is_caddy_backup"
    return 0
}
