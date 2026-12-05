caddy_config() {
    if [[ $1 != "new" && $1 != "cert" ]] && [[ ! $host =~ ^[A-Za-z0-9.-]+$ ]]; then
        err "域名格式不正确: $host"
        return 1
    fi
    is_caddy_site_file=$is_caddy_conf/${host}.conf
    case $1 in
    new)
        mkdir -p $is_caddy_dir $is_caddy_dir/sites $is_caddy_conf
        cat >$is_caddyfile <<-EOF
{
  admin off
  http_port $is_http_port
  https_port $is_https_port
}
import $is_caddy_conf/*.conf
import $is_caddy_dir/sites/*.conf
EOF
        ;;
    *ws* | *httpupgrade* | httpupgrade)
        cat >${is_caddy_site_file} <<<"
${host}:${is_https_port} {
    reverse_proxy ${path} 127.0.0.1:${port}
    import ${is_caddy_site_file}.add
}"
        ;;
    *h2*)
        cat >${is_caddy_site_file} <<<"
${host}:${is_https_port} {
    reverse_proxy ${path} h2c://127.0.0.1:${port}
    import ${is_caddy_site_file}.add
}"
        ;;
    *grpc*)
        cat >${is_caddy_site_file} <<<"
${host}:${is_https_port} {
    reverse_proxy /${path}/* h2c://127.0.0.1:${port}
    import ${is_caddy_site_file}.add
}"
        ;;
    xhttp)
        cat >${is_caddy_site_file} <<<"
${host}:${is_https_port} {
    reverse_proxy ${path}/* h2c://127.0.0.1:${port}
    import ${is_caddy_site_file}.add
}"
        ;;
    *quic*)

        warn "QUIC 传输无法由 Caddy 反代, 已跳过 Caddy 站点配置."
        return 1
        ;;
    proxy)
        cat >${is_caddy_site_file}.add <<<"
reverse_proxy https://$proxy_site {
        header_up Host {upstream_hostport}
}"
        ;;
    cert)

        is_caddy_site_file=$is_caddy_conf/${is_cert_domain}.conf
        cat >$is_caddy_site_file <<<"
${is_cert_domain}:${is_https_port} {
    reverse_proxy https://${is_cert_proxy_site:-$is_random_servername} {
        header_up Host {upstream_hostport}
    }
}"
        ;;
    esac
    [[ $1 != "new" && $1 != 'proxy' && $1 != 'cert' ]] && {
        [[ ! -f ${is_caddy_site_file}.add ]] && echo "#" >${is_caddy_site_file}.add
    }
    if [[ $1 != "new" && -f $is_caddyfile && -x $is_caddy_bin ]]; then
        is_caddy_validate_file=$is_caddy_site_file
        [[ $1 == "proxy" ]] && is_caddy_validate_file=${is_caddy_site_file}.add
        is_caddy_validate_out=$($is_caddy_bin validate --config $is_caddyfile --adapter caddyfile 2>&1)
        if [[ $? != 0 ]]; then
            if [[ $1 == "proxy" ]]; then
                # .add 文件被站点配置 import，不能直接删（会留悬空引用），改写成占位注释
                echo "#" > "$is_caddy_validate_file"
                [[ $is_caddy_validate_out ]] && msg "$is_caddy_validate_out"
                err "Caddy 配置校验失败，伪装配置已重置为空: $is_caddy_validate_file"
            else
                rm -f "$is_caddy_validate_file"
                [[ $is_caddy_validate_out ]] && msg "$is_caddy_validate_out"
                err "Caddy 配置校验失败，已删除 $is_caddy_validate_file"
            fi
            return 1
        fi
    fi
}