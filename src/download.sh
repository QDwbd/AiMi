is_gh_url="${is_gh_url:-${GITHUB_MIRROR:-https://github.com}}"
is_gh_api_url="${is_gh_api_url:-${GITHUB_API_MIRROR:-https://api.github.com}}"
get_latest_version() {
    case $1 in
    core)
        name=$is_core_name
        repo=$is_core_repo
        url="${is_gh_api_url}/repos/${is_core_repo}/releases/latest?v=$RANDOM"
        ;;
    sh)
        name="$is_sh_name 脚本"
        repo=$is_sh_repo
        url="${is_gh_api_url}/repos/$is_sh_repo/releases/latest?v=$RANDOM"
        ;;
    caddy)
        name="Caddy"
        repo=$is_caddy_repo
        url="${is_gh_api_url}/repos/$is_caddy_repo/releases/latest?v=$RANDOM"
        ;;
    esac
    [[ $2 ]] && {
        latest_ver=$2
        unset name url repo
        return
    }
    latest_ver=$(_wget -qO- "$url" | grep tag_name | egrep -o 'v([0-9.]+)')
    [[ ! $latest_ver && $repo ]] && {

        latest_ver=$(_wget -qO- "${is_gh_url}/${repo}/releases/latest" | egrep -o 'releases/tag/v[0-9.]+' | head -n1 | egrep -o 'v[0-9.]+')
    }
    [[ ! $latest_ver ]] && {
        err "获取 ${name} 最新版本失败."
    }
    unset name url repo
}
download() {
    get_latest_version "$1" "$2"
    tmpdir=$(mktemp -d) || err "创建临时目录失败."
    case $1 in
    core)
        name=$is_core_name
        tmpfile=$tmpdir/$is_core.tar.gz
        link="${is_gh_url}/${is_core_repo}/releases/download/${latest_ver}/${is_core}-${latest_ver:1}-linux-${is_arch}.tar.gz"
        download_file
        tar zxf "$tmpfile" --strip-components 1 -C "$is_core_dir/bin" || { rm -rf "$tmpdir"; err "解压 ${name} 失败."; }
        chmod +x "$is_core_bin"
        ;;
    sh)
        name="$is_sh_name 脚本"
        tmpfile=$tmpdir/sh.tar.gz
        link="${is_gh_url}/${is_sh_repo}/releases/download/${latest_ver}/code.tar.gz"
        download_file
        tar zxf "$tmpfile" -C "$is_sh_dir" || { rm -rf "$tmpdir"; err "解压 ${name} 失败."; }
        chmod +x "$is_sh_bin" "${is_sh_bin/$is_sh_name/AiMi}"
        ;;
    caddy)
        name="Caddy"
        tmpfile=$tmpdir/caddy.tar.gz
        link="${is_gh_url}/${is_caddy_repo}/releases/download/${latest_ver}/caddy_${latest_ver:1}_linux_${is_arch}.tar.gz"
        download_file
        tar zxf "$tmpfile" -C "$tmpdir" || { rm -rf "$tmpdir"; err "解压 ${name} 失败."; }
        cp -f "$tmpdir/caddy" "$is_caddy_bin" || { rm -rf "$tmpdir"; err "安装 ${name} 失败：无法复制到 $is_caddy_bin."; }
        chmod +x "$is_caddy_bin" || { rm -rf "$tmpdir"; err "安装 ${name} 失败：无法设置可执行权限."; }
        ;;
    esac
    rm -rf "$tmpdir"
    unset latest_ver
}
download_file() {
    if ! _wget -t 5 -c "$link" -O "$tmpfile"; then
        rm -rf "$tmpdir"
        err "\n下载 ${name} 失败.\n"
    fi
}