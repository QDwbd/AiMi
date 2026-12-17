install_service() {
    if [[ $EUID != 0 ]]; then
        echo "安装服务需要 ROOT 用户." >&2
        return 1
    fi
    local unit_file tmp_unit unit_bak= unit_changed=
    case "$1" in
    "$is_core")
        unit_file=/lib/systemd/system/$is_core.service
        ;;
    caddy)
        unit_file=/lib/systemd/system/caddy.service
        ;;
    *)
        echo "无法识别的服务: $1" >&2
        return 1
        ;;
    esac
    tmp_unit=$(mktemp /lib/systemd/system/.AiMi-unit.XXXXXX) || return 1
    case "$1" in
    "$is_core")
        is_doc_site=https://sing-box.sagernet.org/
        cat >"$tmp_unit" <<EOF

[Unit]
Description=$is_core_name Service
Documentation=$is_doc_site
After=network.target network-online.target nss-lookup.target
Wants=network-online.target
[Service]
User=root
NoNewPrivileges=true
ExecStart=$is_core_bin run -c $is_config_json -C $is_conf_dir
Restart=on-failure
RestartSec=5s
RestartPreventExitStatus=1
LimitNPROC=10000
LimitNOFILE=1048576
PrivateTmp=true
ProtectSystem=full
[Install]
WantedBy=multi-user.target
EOF
        ;;
    caddy)
        cat >"$tmp_unit" <<EOF

[Unit]
Description=Caddy
Documentation=https://caddyserver.com/docs/
After=network.target network-online.target
Requires=network-online.target
[Service]
Type=notify
User=root
Group=root
Environment=HOME=/root
ExecStart=$is_caddy_bin run --environ --config $is_caddyfile --adapter caddyfile
ExecReload=$is_caddy_bin reload --config $is_caddyfile --adapter caddyfile
TimeoutStopSec=5s
LimitNPROC=10000
LimitNOFILE=1048576
PrivateTmp=true
ProtectSystem=full
[Install]
WantedBy=multi-user.target
EOF
        ;;
    esac
    [[ -s "$tmp_unit" ]] || { rm -f "$tmp_unit"; return 1; }
    chmod 644 "$tmp_unit" || { rm -f "$tmp_unit"; return 1; }
    if [[ -f "$unit_file" ]] && cmp -s "$tmp_unit" "$unit_file"; then
        # 内容没变就不覆盖, 也不留备份
        rm -f "$tmp_unit"
    else
        if [[ -f "$unit_file" ]]; then
            unit_bak=$unit_file.bak
            [[ -e "$unit_bak" ]] && unit_bak="$unit_file.bak.$(date +%Y%m%d%H%M%S)"
            cp -a "$unit_file" "$unit_bak" || { rm -f "$tmp_unit"; return 1; }
            warn "已有 $unit_file 已备份为 $unit_bak"
        fi
        mv -f "$tmp_unit" "$unit_file" || { rm -f "$tmp_unit"; return 1; }
        unit_changed=1
    fi
    if ! systemctl daemon-reload || ! systemctl enable "$1"; then
        # unit 没变时 enable 失败不删原有好 unit; 换过新 unit 才回滚:
        # 有旧备份就恢复, 没有就删新 unit, 不留坏 unit
        if [[ $unit_changed ]]; then
            if [[ $unit_bak && -f "$unit_bak" ]]; then
                cp -a "$unit_bak" "$unit_file"
            else
                rm -f "$unit_file"
            fi
            systemctl daemon-reload
        fi
        return 1
    fi
}
