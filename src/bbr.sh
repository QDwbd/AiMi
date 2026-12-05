_open_bbr() {
	# tcp_bbr 在部分发行版是可加载模块，未加载时可用算法列表里没有 bbr，
	# 先尝试加载，失败也不退出（编进内核或容器里没有模块时由后面的检查判断）
	modprobe tcp_bbr &>/dev/null
	[[ $(sysctl -n net.ipv4.tcp_available_congestion_control 2>/dev/null) != *bbr* ]] && err "内核不支持 BBR 优化."
	sed -i '/net.ipv4.tcp_congestion_control/d' /etc/sysctl.conf
	sed -i '/net.core.default_qdisc/d' /etc/sysctl.conf
	echo "net.ipv4.tcp_congestion_control = bbr" >>/etc/sysctl.conf
	echo "net.core.default_qdisc = fq" >>/etc/sysctl.conf
	sysctl -w net.ipv4.tcp_congestion_control=bbr net.core.default_qdisc=fq &>/dev/null
	[[ $(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null) != *bbr* ]] && err "启用 BBR 优化失败."
	echo
	_green "..已经启用 BBR 优化...."
	echo
}
_try_enable_bbr() {
	local _kernel_ver=$(uname -r)
	local _test1=${_kernel_ver%%.*}
	local _test2=${_kernel_ver#*.}
	_test2=${_test2%%.*}
	if [[ $_test1 -eq 4 && $_test2 -ge 9 ]] || [[ $_test1 -ge 5 ]]; then
		_open_bbr
	else
		err "不支持启用 BBR 优化."
	fi
}