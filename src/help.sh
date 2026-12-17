show_help() {
    case "$1" in
    api | x25519 | tls | run | uuid | version)
        "$is_core_bin" help "$1" "${@:2}"
        ;;
    *)
        msg "$is_sh_name script $is_sh_ver by $author"
        msg "Usage: $is_sh_name [options]... [args]... "
        msg
        help_info=(
            "基本:"
            "   v, version                                      显示当前版本"
            "   ip                                              返回当前主机的 IP"
            "   pbk                                             同等于 $is_sh_name generate reality-keypair"
            "   get-port                                        返回一个可用的端口"
            "   ss2022 [method]                                 返回 Shadowsocks 2022 密码 (aes-128 方法须带 method, 如 ss2022 2022-blake3-aes-128-gcm)\n"
            "一般:"
            "   a, add [protocol] [args... | auto]              添加配置 (参数 auto 表示自动生成)"
            "       add *TLS [host] [uuid] [/path]              添加带域名的 TLS 配置 (如 VLESS-WS-TLS, trojan 类密码填 uuid 位)"
            "       add ws/tuic [port] [uuid] [domain]          添加 VMess-WS 或 TUIC 配置 (domain 仅 tuic; 没有 vmess 别名)"
            "       add trojan/hy2/anytls [port] [pass] [domain]  添加 Trojan/Hysteria2/AnyTLS 配置 (AnyTLS 需核心 >= 1.12.0)"
            "       add reality/rh2 [port] [uuid] [sni]         添加 VLESS-REALITY / VLESS-HTTP2-REALITY 配置"
            "       add ss [port] [password] [method]           添加 Shadowsocks 配置"
            "       add socks/mixed [port] [username] [password]  添加 Socks / Mixed (HTTP + SOCKS 混合入站) 配置"
            "       add direct [port] [remote_addr] [remote_port]  添加 Direct 入站转发配置"
            "       add snell [port] [psk] [version]            添加 Snell 配置 (版本 5 或 6, 需核心 >= 1.14.0)"
            "       add shadowtls [port] [pass] [ver] [shake]   添加 ShadowTLS 配置 (版本 1/2/3, 自动补内层 Shadowsocks)"
            "       add naive [port] [username] [password] [domain]  添加 Naive 配置 (必须给域名申请证书, 客户端无法跳过校验)"
            "       [domain]                                    可选: trojan/hysteria2/tuic/anytls/naive 末尾加域名申请受信任证书 (naive 必须, 其余可自签)"
            "   cert [domain]                                   申请/复用受信任证书; 已有站点不覆盖, 只重启 Caddy 触发申请/续期, 无站点才建伪装站"
            "   relay [name] [server] [port] [password]         添加中转; 首参是已有节点名则改该节点, 否则作落地地址新建独立中转"
            "   c, change [name] [option] [args... | auto]      更改配置"
            "   d, del [name]                                   删除配置** (命令行直接删除, 主菜单回车删除、输入 n 取消)"
            "   i, info [name]                                  查看配置"
            "   client [name]                                   生成对应的 $is_core_name 客户端配置 (Direct 不支持; Naive 需 >= 1.13.0, Snell 需 >= 1.14.0)"
            "   url [name]                                      分享链接 (Snell/ShadowTLS/Direct 无链接)"
            "   log                                             查看日志"
            "   logerr                                          只看报错日志"
            "更改:"
            "   full [name] [...]                               更改多个参数"
            "   id [name] [uuid | auto]                         更改 UUID"
            "   host [name] [domain]                            更改域名"
            "   port [name] [port | auto]                       更改端口"
            "   path [name] [path | auto]                       更改路径"
            "   passwd [name] [password | auto]                 更改密码"
            "   key [name] [Private key | auto] [Public key]    更改密钥"
            "   method [name] [method | auto]                   更改加密方式"
            "   door-addr [name] [addr]                         更改目标地址 (仅 Direct, 别名 dda)"
            "   door-port [name] [port]                         更改目标端口 (仅 Direct, 别名 ddp)"
            "   user [name] [username]                          更改用户名 (Socks/Mixed/Naive, 别名 username)"
            "   sni [name] [ ip | domain]                       更改 serverName"
            "   new [name] [...]                                更改协议"
            "   web [name] [domain]                             更改伪装网站\n"
            "进阶:"
            "   dns [11|88|gg|cf|family|none|set 地址]          设置 DNS (1.13+ 新版格式, set 支持逗号多地址/别名/local)"
            "   dd, ddel [name...]                              删除多个配置** (无确认; 名字须能唯一匹配)"
            "   fix [name]                                      修复一个配置"
            "   fix-all                                         修复全部配置"
            "   fix-caddyfile                                   修复 Caddyfile"
            "   fix-config.json                                 修复 config.json (保留已有 dns/route/ntp/outbounds)\n"
            "管理:"
            "   un, uninstall                                   卸载 (回车删除, 输入 n 取消)"
            "   u, update [core | sh | caddy] [ver]             更新"
            "   U, update.sh                                    更新脚本"
            "   s, status                                       运行状态"
            "   start, stop, r, restart [caddy]                 启动, 停止, 重启"
            "   t, test                                         测试运行 (已在运行则跳过, 起不来才前台运行看报错)"
            "   reinstall                                       重装脚本 (先卸载删全部配置再重装)\n"
            "测试:"
            "   debug [name]                                    显示一些 debug 信息, 仅供参考"
            "   gen [...]                                       同等于 add, 但只显示 JSON 内容, 不创建文件, 测试使用"
            "   no-auto-tls [...]                               同等于 add, 但禁止自动配置 TLS, 仅 *TLS/anytls/snell/shadowtls/naive"
            "其他:"
            "   bbr                                             启用 BBR, 如果支持"
            "   bin [...]                                       运行 $is_core_name 命令, 例如: $is_sh_name bin help"
            "   check/format/generate/merge/rule-set/run/tools  透传同名 $is_core_name 命令, 例如: $is_sh_name generate uuid"
            "   h, help                                         显示此帮助界面\n"
        )
        if [[ $1 ]]; then
            is_help_key=${1,,}
            is_help_hits=()
            for v in "${help_info[@]}"; do
                [[ " $v " == *" $is_help_key "* || " $v " == *" $is_help_key,"* ]] && is_help_hits+=("$v")
            done
            if [[ ${#is_help_hits[@]} -gt 0 ]]; then
                for v in "${is_help_hits[@]}"; do
                    msg "$v"
                done
                return
            fi
            warn "未知选项 '$1'"
        fi
        for v in "${help_info[@]}"; do
            msg "$v"
        done
        msg "谨慎使用 del, ddel, 命令行执行会直接删除配置; 主菜单删除回车删除, 输入 n 取消"
        msg "反馈问题) $(msg_ul "https://github.com/${is_sh_repo}/issues") "
        ;;
    esac
}
about() {
    msg
    msg "------------- 关于 -------------"
    msg "$is_sh_name script $is_sh_ver by $author"
    msg "$is_core_ver: $is_core_status"
    msg
    [[ $is_caddy ]] && {
        msg "Caddy $is_caddy_ver: $is_caddy_status"
        msg
    }
    msg "项目地址:"
    msg "https://github.com/${is_sh_repo}"
    msg
    msg "反馈问题:"
    msg "https://github.com/${is_sh_repo}/issues"
    msg
}