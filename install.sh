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
    echo -e "\n$is_err $*\n" && exit 1
}
warn() {
    echo -e "\n$is_warn $*\n"
}
cmd=$(type -P apt-get || type -P yum)
is_wget=$(type -P wget)
# 环境检查放到参数解析之后调用，这样 -h/--help 和未知参数在任何情况下都能先处理
check_env() {
    [[ $EUID != 0 ]] && err "当前非 ${yellow}ROOT用户.${none}"
    cmd=$(type -P apt-get || type -P yum)
    [[ ! $cmd ]] && err "此脚本仅支持 ${yellow}(Ubuntu or Debian or CentOS)${none}."
    type -P systemctl >/dev/null || {
        err "此系统缺少 ${yellow}(systemctl)${none}, 请尝试执行:${yellow} ${cmd} install systemd -y ${none}来修复此错误."
    }
    case $(uname -m) in
    amd64 | x86_64)
        is_arch=amd64
        ;;
    *aarch64* | *armv8*)
        is_arch=arm64
        ;;
    *)
        err "此脚本仅支持 64 位系统..."
        ;;
    esac
}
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
is_gh_url="${GITHUB_MIRROR:-https://github.com}"
is_gh_api_url="${GITHUB_API_MIRROR:-https://api.github.com}"
is_pkg="wget tar"
is_config_json=$is_core_dir/config.json
tmp_var_lists=(
    tmpcore
    tmpsh
    tmpjq
    is_core_ok
    is_sh_ok
    is_jq_ok
    is_pkg_ok
)
tmpdir=$(mktemp -d) || err "创建临时目录失败."
trap 'rm -rf "$tmpdir"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
for i in "${tmp_var_lists[@]}"; do
    export "$i=$tmpdir/$i"
done
load() {
    . "$is_sh_dir/src/$1"
}
_wget() {
    # wget 不认 socks5 代理, 用 curl -x 代替 (参数只用到下面这几种, 逐个翻译)
    if [[ $proxy == socks5://* || $proxy == socks5h://* ]]; then
        local args=(-fL)
        while [[ $# -gt 0 ]]; do
            case "$1" in
            -qO-) args+=(-sS) ;;
            -4 | -6) args+=("$1") ;;
            -t) args+=(--retry "$(( $2 > 0 ? $2 - 1 : 0 ))"); shift ;;
            -T) args+=(--connect-timeout "$2" --max-time "$2"); shift ;;
            --show-progress) args+=(--progress-bar) ;;
            -c) args+=(-C -) ;;
            -O) args+=(-o "$2"); shift ;;
            *) args+=("$1") ;;
            esac
            shift
        done
        curl -x "$proxy" "${args[@]}"
        return
    fi
    [[ $proxy ]] && export https_proxy="$proxy"
    wget "$@"
}
msg() {
    case "$1" in
    warn)
        local color=$yellow
        ;;
    err)
        local color=$red
        ;;
    ok)
        local color=$green
        ;;
    esac
    echo -e "${color}$(date +'%T')${none}) ${2}"
}
show_help() {
    echo -e "Usage: $0 [-f xxx | -l | -p xxx | -v xxx | -h]"
    echo -e "  -f, --core-file <path>          自定义 $is_core_name 文件路径, e.g., -f /root/$is_core-linux-amd64.tar.gz"
    echo -e "  -l, --local-install             本地获取安装脚本, 使用当前目录"
    echo -e "  -p, --proxy <addr>              使用代理下载, e.g., -p http://127.0.0.1:30666 or -p socks5://127.0.0.1:30666"
    echo -e "  -v, --core-version <ver>        自定义 $is_core_name 版本, e.g., -v v1.8.13"
    echo -e "  -h, --help                      显示此帮助界面\n"
    echo -e "  环境变量 GITHUB_MIRROR / GITHUB_API_MIRROR 可指定下载镜像, e.g., GITHUB_MIRROR=https://ghproxy.com/https://github.com"
    exit "${1:-0}"
}
install_pkg() {
    local missing=()
    local i
    for i in "$@"; do
        type -P "$i" >/dev/null || missing+=("$i")
    done
    if [[ ${#missing[@]} -eq 0 ]]; then
        >"$is_pkg_ok"
        return
    fi
    msg warn "安装依赖包 > ${missing[*]}"
    if [[ $cmd == *yum* ]]; then
        # yum update 会全系统升级，这里只刷新缓存、只装缺的包；-q 保留报错输出
        yum makecache -q
    else
        for _ in $(seq 1 30); do
            fuser /var/lib/dpkg/lock-frontend /var/lib/dpkg/lock /var/lib/apt/lists/lock &>/dev/null || break
            sleep 2
        done
        "$cmd" -o DPkg::Lock::Timeout=120 update -qq
    fi
    for _ in 1 2 3; do
        if [[ $cmd == *yum* ]]; then
            "$cmd" install -y -q "${missing[@]}"
        else
            "$cmd" -o DPkg::Lock::Timeout=120 install -y -q "${missing[@]}"
        fi
        if [[ $? == 0 ]]; then
            >"$is_pkg_ok"
            break
        fi
        sleep 3
    done
}
download() {
    case "$1" in
    core)
        [[ ! $is_core_ver ]] && is_core_ver=$(_wget -T 10 -t 1 -qO- "${is_gh_api_url}/repos/${is_core_repo}/releases/latest?v=$RANDOM" | grep tag_name | grep -E -o 'v[0-9]+(\.[0-9]+)+(-[0-9A-Za-z.-]+)?' | head -n1)
        [[ ! $is_core_ver ]] && is_core_ver=$(_wget -T 10 -t 1 -qO- "${is_gh_url}/${is_core_repo}/releases/latest" | grep -E -o 'releases/tag/v[0-9][0-9A-Za-z.-]*' | head -n1 | sed 's|releases/tag/||')
        [[ $is_core_ver ]] && link="${is_gh_url}/${is_core_repo}/releases/download/${is_core_ver}/${is_core}-${is_core_ver:1}-linux-${is_arch}.tar.gz"
        name=$is_core_name
        tmpfile=$tmpcore
        is_ok=$is_core_ok
        ;;
    sh)
        link=${is_gh_url}/${is_sh_repo}/releases/latest/download/code.tar.gz
        name="$is_sh_name 脚本"
        tmpfile=$tmpsh
        is_ok=$is_sh_ok
        ;;
    jq)
        link=${is_gh_url}/jqlang/jq/releases/download/jq-1.8.1/jq-linux-$is_arch
        name="jq"
        tmpfile=$tmpjq
        is_ok=$is_jq_ok
        ;;
    esac
    [[ $link ]] && {
        msg warn "下载 ${name} > ${link}"
        if _wget -t 3 --show-progress -c "$link" -O "$tmpfile"; then
            mv -f "$tmpfile" "$is_ok" || msg err "保存下载文件失败: $is_ok"
        else
            msg err "下载 ${name} 失败: ${link}"
        fi
    }
}
get_ip() {
    local ip_line
    ip_line=$(_wget -T 10 -t 1 -4 -qO- https://one.one.one.one/cdn-cgi/trace 2>/dev/null | sed -n 's/^ip=//p' | head -n1)
    [[ -z $ip_line ]] && ip_line=$(_wget -T 10 -t 1 -6 -qO- https://one.one.one.one/cdn-cgi/trace 2>/dev/null | sed -n 's/^ip=//p' | head -n1)
    [[ -z $ip_line ]] && ip_line=$(hostname -I 2>/dev/null | awk '{print $1}')
    [[ $ip_line ]] && export ip="$ip_line"
}
check_status() {
    [[ ! -f "$is_pkg_ok" ]] && {
        msg err "安装依赖包失败"
        if [[ $cmd == *yum* ]]; then
            msg err "请尝试手动安装依赖包: $cmd makecache; $cmd install -y $is_pkg"
        else
            msg err "请尝试手动安装依赖包: $cmd update; $cmd install -y $is_pkg"
        fi
        is_fail=1
    }
    if [[ $is_wget ]]; then
        [[ ! -f "$is_core_ok" ]] && {
            msg err "下载 ${is_core_name} 失败"
            is_fail=1
        }
        [[ ! -f "$is_sh_ok" ]] && {
            msg err "下载 ${is_sh_name} 脚本失败"
            is_fail=1
        }
        [[ ! -f "$is_jq_ok" ]] && {
            msg err "下载 jq 失败"
            is_fail=1
        }
    else
        [[ ! $is_fail ]] && {
            is_wget=1
            [[ ! $is_core_file ]] && download core &
            [[ ! $local_install ]] && download sh &
            [[ $jq_not_found ]] && download jq &
            get_ip
            wait
            check_status
        }
    fi
    [[ $is_fail ]] && {
        exit_and_del_tmpdir
    }
}
pass_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
        -f | --core-file)
            [[ -z ${2:-} ]] && {
                err "($1) 缺少必需参数, 正确使用示例: [$1 /root/$is_core-linux-amd64.tar.gz]"
            } || [[ ! -f "$2" ]] && {
                err "($2) 不是一个常规的文件."
            }
            is_core_file=$2
            shift 2
            ;;
        -l | --local-install)
            [[ ! -f "${PWD}/src/core.sh" || ! -f "${PWD}/$is_sh_name.sh" ]] && {
                err "当前目录 (${PWD}) 非完整的脚本目录."
            }
            local_install=1
            shift 1
            ;;
        -p | --proxy)
            [[ -z ${2:-} ]] && {
                err "($1) 缺少必需参数, 正确使用示例: [$1 http://127.0.0.1:30666 or -p socks5://127.0.0.1:30666]"
            }
            case "$2" in
            http://* | https://*) ;;
            socks5://* | socks5h://*)
                type -P curl >/dev/null || err "socks5 代理需要 curl, 请先安装 curl 或改用 http 代理."
                ;;
            *) err "($2) 不是有效的代理地址, 正确使用示例: [$1 http://127.0.0.1:30666 or -p socks5://127.0.0.1:30666]" ;;
            esac
            proxy=$2
            shift 2
            ;;
        -v | --core-version)
            [[ -z ${2:-} ]] && {
                err "($1) 缺少必需参数, 正确使用示例: [$1 v1.8.13]"
            }
            [[ $2 =~ ^v?[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]] || {
                err "($2) 不是有效的版本号, 正确使用示例: [$1 v1.8.13]"
            }
            is_core_ver=v${2#v}
            shift 2
            ;;
        -h | --help)
            show_help
            ;;
        *)
            echo -e "\n${is_err} ($1) 为未知参数...\n"
            show_help 1
            ;;
        esac
    done
    [[ $is_core_ver && $is_core_file ]] && {
        err "无法同时自定义 ${is_core_name} 版本和 ${is_core_name} 文件."
    }
}
exit_and_del_tmpdir() {
    rm -rf "$tmpdir"
    if [[ ! ${1:-} ]]; then
        msg err "安装失败."
        echo -e "反馈问题) https://github.com/${is_sh_repo}/issues"
        echo
        exit 1
    fi
    exit 0
}
main() {
    # -h/--help 在任何位置都可用，不被 root/环境/已安装检查挡住
    local arg
    for arg in "$@"; do
        case "$arg" in
        -h | --help) show_help ;;
        esac
    done
    [[ $# -gt 0 ]] && pass_args "$@"
    check_env
    [[ -f "$is_sh_bin" && -d "$is_core_dir/bin" && -d "$is_sh_dir" && -d "$is_conf_dir" ]] && {
        err "检测到脚本已安装, 如需重装请使用${green} ${is_sh_name} reinstall ${none}命令."
    }
    clear
    echo
    echo "........... $is_sh_name script by $author .........."
    echo
    msg warn "开始安装..."
    if [[ -e "$is_sh_bin" || -L "$is_sh_bin" || -d "$is_core_dir/bin" || -d "$is_sh_dir" || -d "$is_conf_dir" ]]; then
        is_partial_install=1
        warn "检测到残缺安装, 将备份已有的脚本/核心目录后覆盖安装, 已有配置目录不会删除."
    fi
    [[ $is_core_ver ]] && msg warn "${is_core_name} 版本: ${yellow}$is_core_ver${none}"
    [[ $proxy ]] && msg warn "使用代理: ${yellow}$proxy${none}"
    mkdir -p "$tmpdir" || err "创建临时目录失败."
    [[ $is_core_file ]] && {
        cp -f "$is_core_file" "$is_core_ok" || err "复制核心文件失败: $is_core_file"
        msg warn "${yellow}${is_core_name} 文件使用 > $is_core_file${none}"
    }
    [[ $local_install ]] && {
        >"$is_sh_ok"
        msg warn "${yellow}本地获取安装脚本 > $PWD ${none}"
    }
    timedatectl set-ntp true &>/dev/null || is_ntp_on=1
    install_pkg wget tar &
    if type -P jq >/dev/null; then
        >"$is_jq_ok"
    else
        jq_not_found=1
    fi
    [[ $is_wget ]] && {
        [[ ! $is_core_file ]] && download core &
        [[ ! $local_install ]] && download sh &
        [[ $jq_not_found ]] && download jq &
        get_ip
    }
    wait
    check_status
    if [[ $is_core_file ]]; then
        mkdir -p "$tmpdir/testzip" || { msg err "创建临时目录失败."; exit_and_del_tmpdir; }
        tar zxf "$is_core_ok" --strip-components 1 -C "$tmpdir/testzip" &>/dev/null || {
            msg err "${is_core_name} 文件无法通过测试."
            exit_and_del_tmpdir
        }
        [[ ! -f "$tmpdir/testzip/$is_core" ]] && {
            msg err "${is_core_name} 文件无法通过测试."
            exit_and_del_tmpdir
        }
    fi
    [[ ! $ip ]] && err "获取服务器 IP 失败，安装失败."
    # 覆盖前先备份残缺安装留下的脚本/核心目录和已有的命令、jq，备份失败就不覆盖
    if [[ $is_partial_install && ( -d "$is_sh_dir" || -d "$is_core_dir/bin" ) ]]; then
        mkdir -p "$is_core_dir"
        backup_dir=$(mktemp -d "$is_core_dir/.backup.XXXXXX") || {
            msg err "创建备份目录失败, 已中止安装."
            exit_and_del_tmpdir
        }
        chmod 700 "$backup_dir"
        if [[ -d "$is_sh_dir" ]]; then
            cp -a "$is_sh_dir" "$backup_dir/sh" || {
                msg err "备份已有脚本目录失败, 已中止安装."
                exit_and_del_tmpdir
            }
        fi
        if [[ -d "$is_core_dir/bin" ]]; then
            cp -a "$is_core_dir/bin" "$backup_dir/bin" || {
                msg err "备份已有核心目录失败, 已中止安装."
                exit_and_del_tmpdir
            }
        fi
        msg warn "已有的脚本/核心目录已备份到 ${yellow}$backup_dir${none}, 确认无用后可手动删除."
    fi
    local link
    for link in "$is_sh_bin" "${is_sh_bin/$is_sh_name/万物}"; do
        if [[ -e "$link" || -L "$link" ]] && [[ $(readlink "$link" 2>/dev/null) != "$is_sh_dir/$is_sh_name.sh" ]]; then
            link_bak=$link.bak
            [[ -e "$link_bak" ]] && link_bak="$link.bak.$(date +%Y%m%d%H%M%S)"
            cp -a "$link" "$link_bak" || {
                msg err "备份已有命令 $link 失败, 已中止安装."
                exit_and_del_tmpdir
            }
            msg warn "已有命令 $link 已备份为 $link_bak"
        fi
    done
    if [[ $jq_not_found && -e /usr/bin/jq ]]; then
        jq_bak=/usr/bin/jq.bak
        [[ -e "$jq_bak" ]] && jq_bak="/usr/bin/jq.bak.$(date +%Y%m%d%H%M%S)"
        cp -a /usr/bin/jq "$jq_bak" || {
            msg err "备份已有 /usr/bin/jq 失败, 已中止安装."
            exit_and_del_tmpdir
        }
        msg warn "已有 /usr/bin/jq 已备份为 $jq_bak"
    fi
    mkdir -p "$is_sh_dir" || { msg err "创建脚本目录失败."; exit_and_del_tmpdir; }
    chmod 755 "$is_core_dir" "$is_sh_dir" || { msg err "设置目录权限失败."; exit_and_del_tmpdir; }
    if [[ $local_install ]]; then
        mkdir -p "$is_sh_dir/src" || { msg err "创建脚本目录失败."; exit_and_del_tmpdir; }
        cp -f "$PWD/$is_sh_name.sh" "$is_sh_dir/" || { msg err "复制本地脚本失败."; exit_and_del_tmpdir; }
        cp -rf "$PWD/src/." "$is_sh_dir/src/" || { msg err "复制本地脚本失败."; exit_and_del_tmpdir; }
    else
        tar zxf "$is_sh_ok" -C "$is_sh_dir" || {
            msg err "解压 ${is_sh_name} 脚本失败."
            exit_and_del_tmpdir
        }
    fi
    mkdir -p "$is_core_dir/bin" || { msg err "创建核心目录失败."; exit_and_del_tmpdir; }
    chmod 755 "$is_core_dir/bin" || { msg err "设置目录权限失败."; exit_and_del_tmpdir; }
    if [[ $is_core_file ]]; then
        cp -rf "$tmpdir"/testzip/* "$is_core_dir/bin"/ || { msg err "复制核心文件失败."; exit_and_del_tmpdir; }
    else
        tar zxf "$is_core_ok" --strip-components 1 -C "$is_core_dir/bin" || {
            msg err "解压 ${is_core_name} 失败."
            exit_and_del_tmpdir
        }
    fi
    grep -qxF "alias AiMi=$is_sh_bin" /root/.bashrc 2>/dev/null || echo "alias AiMi=$is_sh_bin" >>/root/.bashrc
    ln -sf "$is_sh_dir/$is_sh_name.sh" "$is_sh_bin" || { msg err "创建命令链接失败."; exit_and_del_tmpdir; }
    ln -sf "$is_sh_dir/$is_sh_name.sh" "${is_sh_bin/$is_sh_name/万物}" || { msg err "创建命令链接失败."; exit_and_del_tmpdir; }
    if [[ $jq_not_found ]]; then
        mv -f "$is_jq_ok" /usr/bin/jq || { msg err "安装 jq 失败."; exit_and_del_tmpdir; }
    fi
    chmod 755 "$is_core_bin" "$is_sh_dir/$is_sh_name.sh" || { msg err "设置文件权限失败."; exit_and_del_tmpdir; }
    [[ -f /usr/bin/jq ]] && { chmod 755 /usr/bin/jq || { msg err "设置 jq 权限失败."; exit_and_del_tmpdir; }; }
    mkdir -p "$is_log_dir" || { msg err "创建日志目录失败."; exit_and_del_tmpdir; }
    chmod 700 "$is_log_dir" || { msg err "设置日志目录权限失败."; exit_and_del_tmpdir; }
    msg ok "生成配置文件..."
    load systemd.sh
    is_new_install=1
    install_service "$is_core" &>/dev/null || {
        msg err "安装 ${is_core_name} 服务失败."
        exit_and_del_tmpdir
    }
    # 默认开启 BBR：内核支持时自动开启，不支持或开启失败时不影响安装
    _bbr_ver=$(uname -r)
    _bbr_major=${_bbr_ver%%.*}
    _bbr_minor=${_bbr_ver#*.}
    _bbr_minor=${_bbr_minor%%.*}
    if [[ $_bbr_major =~ ^[0-9]+$ && $_bbr_minor =~ ^[0-9]+$ ]] && { [[ $_bbr_major -eq 4 && $_bbr_minor -ge 9 ]] || [[ $_bbr_major -ge 5 ]]; }; then
        load bbr.sh
        ( _try_enable_bbr ) || true
    fi
    mkdir -p "$is_conf_dir" || { msg err "创建配置目录失败."; exit_and_del_tmpdir; }
    chmod 700 "$is_conf_dir" || { msg err "设置配置目录权限失败."; exit_and_del_tmpdir; }
    load core.sh
    add reality || { msg err "添加默认节点失败."; exit_and_del_tmpdir; }
    ls "$is_conf_dir"/*.json >/dev/null 2>&1 || { msg err "默认节点配置未生成, 安装失败."; exit_and_del_tmpdir; }
    # 验证 sing-box 真跑起来了（add reality 后台重启，需等一会再查）
    is_install_ok=
    for i in 1 2 3 4 5; do
        sleep 2
        systemctl is-active --quiet "$is_core" && { is_install_ok=1; break; }
    done
    [[ ! $is_install_ok ]] && {
        msg err "安装失败：$is_core_name 未能启动，请检查配置与日志."
        exit 1
    }
    exit_and_del_tmpdir ok
}
main "$@"