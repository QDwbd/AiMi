_open_bbr() {
	modprobe tcp_bbr &>/dev/null
	modprobe sch_fq &>/dev/null
	local available
	available=$(sysctl -n net.ipv4.tcp_available_congestion_control 2>/dev/null)
	case " $available " in
	*" bbr "*) ;;
	*)
		_red "内核不支持 BBR 优化."
		return 1
		;;
	esac
	sysctl -w net.ipv4.tcp_congestion_control=bbr net.core.default_qdisc=fq &>/dev/null
	if [[ $(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null) != bbr || $(sysctl -n net.core.default_qdisc 2>/dev/null) != fq ]]; then
		_red "启用 BBR 优化失败: 运行时未完全生效 (tcp_congestion_control=$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null), default_qdisc=$(sysctl -n net.core.default_qdisc 2>/dev/null)), 未写入持久配置."
		return 1
	fi
	mkdir -p /etc/sysctl.d || {
		_red "BBR 已运行时生效, 但创建 /etc/sysctl.d 失败, 重启后会失效."
		return 1
	}
	{
		echo "net.ipv4.tcp_congestion_control = bbr"
		echo "net.core.default_qdisc = fq"
	} >/etc/sysctl.d/99-zz-aimi-bbr.conf || {
		_red "BBR 已运行时生效, 但写入 /etc/sysctl.d/99-zz-aimi-bbr.conf 失败, 重启后会失效."
		return 1
	}
	if [[ -f /etc/sysctl.conf ]]; then
		sed -i --follow-symlinks '/^[[:space:]]*-\?net\.ipv4\.tcp_congestion_control[[:space:]]*=/d; /^[[:space:]]*-\?net\.core\.default_qdisc[[:space:]]*=/d' /etc/sysctl.conf || {
			_red "BBR 已运行时生效, 但清理 /etc/sysctl.conf 失败, 重启后可能失效."
			return 1
		}
	fi
	echo
	_green "..已经启用 BBR 优化...."
	echo
}
_try_enable_bbr() {
	local _kernel_ver=$(uname -r)
	local _test1=${_kernel_ver%%.*}
	local _test2=${_kernel_ver#*.}
	_test2=${_test2%%.*}
	if [[ $_test1 =~ ^[0-9]+$ && $_test2 =~ ^[0-9]+$ ]] && { [[ $_test1 -eq 4 && $_test2 -ge 9 ]] || [[ $_test1 -ge 5 ]]; }; then
		_open_bbr
	else
		_red "不支持启用 BBR 优化."
		return 1
	fi
}
