is_gh_url="${is_gh_url:-${GITHUB_MIRROR:-https://github.com}}"
is_gh_api_url="${is_gh_api_url:-${GITHUB_API_MIRROR:-https://api.github.com}}"
get_latest_version() {
    case "$1" in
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
    *)
        err "无法识别的更新对象: $1"
        ;;
    esac
    if [[ ${2:-} ]]; then
        [[ $2 =~ ^v[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]] || err "($2) 不是有效的版本号, 正确使用示例: v1.8.13"
        latest_ver=$2
        unset name url repo
        return
    fi
    # 完整解析版本号, 包括 v1.12.0-beta.1 这类预发布后缀, 不要截断
    latest_ver=$(_wget -T 10 -t 1 -qO- "$url" | grep tag_name | grep -E -o 'v[0-9]+(\.[0-9]+)+(-[0-9A-Za-z.-]+)?' | head -n1)
    if [[ ! $latest_ver && $repo ]]; then
        latest_ver=$(_wget -T 10 -t 1 -qO- "${is_gh_url}/${repo}/releases/latest" | grep -E -o 'releases/tag/v[0-9][0-9A-Za-z.-]*' | head -n1 | sed 's|releases/tag/||')
    fi
    [[ ! $latest_ver ]] && {
        err "获取 ${name} 最新版本失败."
    }
    unset name url repo
}
# 把暂存目录换到目标位置: 旧目录先移到备份处, 换入失败时移回旧目录
_swap_dir() {
    # $1 暂存目录 $2 目标目录 $3 旧目录备份位置
    if [[ -d "$2" ]]; then
        mv "$2" "$3" || return 1
    fi
    if ! mv "$1" "$2"; then
        rm -rf "$2"
        [[ -d "$3" ]] && mv "$3" "$2"
        return 1
    fi
}
download() {
    case "$1" in
    core | sh | caddy) ;;
    *) err "无法识别的更新对象: $1" ;;
    esac
    get_latest_version "$1" "${2:-}"
    tmpdir=$(mktemp -d) || err "创建临时目录失败."
    trap 'rm -rf "$tmpdir"' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    case "$1" in
    core)
        name=$is_core_name
        tmpfile=$tmpdir/$is_core.tar.gz
        link="${is_gh_url}/${is_core_repo}/releases/download/${latest_ver}/${is_core}-${latest_ver:1}-linux-${is_arch}.tar.gz"
        download_file
        # 先解压到暂存目录, 成功后才整体换入, 不原地覆盖运行中的核心
        mkdir -p "$tmpdir/new-bin" || err "创建暂存目录失败, 原版本未改动."
        tar zxf "$tmpfile" --strip-components 1 -C "$tmpdir/new-bin" || err "解压 ${name} 失败, 原版本未改动."
        # 旧 bin 里自备的文件 (自签证书等) 不在核心包里, 换入前全部带过去;
        # 新包里已有的同名文件以新包为准, 不覆盖
        local old_file
        for old_file in "$is_core_dir/bin"/* "$is_core_dir/bin"/.[!.]*; do
            [[ -e "$old_file" || -L "$old_file" ]] || continue
            [[ -e "$tmpdir/new-bin/$(basename "$old_file")" || -L "$tmpdir/new-bin/$(basename "$old_file")" ]] && continue
            cp -a "$old_file" "$tmpdir/new-bin/" || err "保留旧核心目录文件失败: $old_file, 原版本未改动."
        done
        [[ -f "$tmpdir/new-bin/tls.cer" ]] && { chmod 644 "$tmpdir/new-bin/tls.cer" || err "设置证书权限失败, 原版本未改动."; }
        [[ -f "$tmpdir/new-bin/tls.key" ]] && { chmod 600 "$tmpdir/new-bin/tls.key" || err "设置私钥权限失败, 原版本未改动."; }
        chmod 755 "$tmpdir/new-bin" "$tmpdir/new-bin/$is_core" || err "解压 ${name} 失败, 原版本未改动."
        mkdir -p "$is_core_dir" || err "创建 $is_core_dir 失败."
        if ! _swap_dir "$tmpdir/new-bin" "$is_core_dir/bin" "$tmpdir/old-bin"; then
            if [[ -d "$tmpdir/old-bin" ]]; then
                trap - EXIT INT TERM
                err "更新 ${name} 失败且自动回滚失败, 旧版本备份在 $tmpdir/old-bin, 请手动恢复到 $is_core_dir/bin"
            fi
            err "更新 ${name} 失败, 已回滚到原版本."
        fi
        ;;
    sh)
        name="$is_sh_name 脚本"
        tmpfile=$tmpdir/sh.tar.gz
        link="${is_gh_url}/${is_sh_repo}/releases/download/${latest_ver}/code.tar.gz"
        download_file
        # 同样先解压到暂存目录再整体换入, 不覆盖正在运行的脚本文件
        mkdir -p "$tmpdir/new-sh" || err "创建暂存目录失败, 原版本未改动."
        tar zxf "$tmpfile" -C "$tmpdir/new-sh" || err "解压 ${name} 失败, 原版本未改动."
        chmod 755 "$tmpdir/new-sh" "$tmpdir/new-sh/$is_sh_name.sh" || err "解压 ${name} 失败, 原版本未改动."
        mkdir -p "$is_core_dir" || err "创建 $is_core_dir 失败."
        if ! _swap_dir "$tmpdir/new-sh" "$is_sh_dir" "$tmpdir/old-sh"; then
            if [[ -d "$tmpdir/old-sh" ]]; then
                trap - EXIT INT TERM
                err "更新 ${name} 失败且自动回滚失败, 旧版本备份在 $tmpdir/old-sh, 请手动恢复到 $is_sh_dir"
            fi
            err "更新 ${name} 失败, 已回滚到原版本."
        fi
        if [[ -L "$is_sh_bin" || ! -e "$is_sh_bin" ]]; then
            ln -sf "$is_sh_dir/$is_sh_name.sh" "$is_sh_bin" || warn "创建命令链接 $is_sh_bin 失败, 请手动确认."
        else
            warn "$is_sh_bin 已存在且不是软链接, 未覆盖, 请手动确认."
        fi
        ;;
    caddy)
        name="Caddy"
        tmpfile=$tmpdir/caddy.tar.gz
        link="${is_gh_url}/${is_caddy_repo}/releases/download/${latest_ver}/caddy_${latest_ver:1}_linux_${is_arch}.tar.gz"
        download_file
        mkdir -p "$tmpdir/new-caddy" || err "创建暂存目录失败, 原版本未改动."
        tar zxf "$tmpfile" -C "$tmpdir/new-caddy" || err "解压 ${name} 失败, 原版本未改动."
        chmod 755 "$tmpdir/new-caddy/caddy" || err "解压 ${name} 失败, 原版本未改动."
        # 旧二进制先备份; 新文件经同目录临时文件改名换入, 失败时旧文件不受影响
        if [[ -f "$is_caddy_bin" ]]; then
            cp -a "$is_caddy_bin" "$tmpdir/caddy-old" || err "备份旧 ${name} 失败, 原版本未改动."
        fi
        local tmpbin
        tmpbin=$(mktemp "$(dirname "$is_caddy_bin")/.caddy.XXXXXX") || err "安装 ${name} 失败: 无法创建临时文件, 原版本未改动."
        if ! cp -f "$tmpdir/new-caddy/caddy" "$tmpbin" || ! chmod 755 "$tmpbin" || ! mv -f "$tmpbin" "$is_caddy_bin"; then
            rm -f "$tmpbin"
            err "安装 ${name} 失败, 原版本未改动."
        fi
        ;;
    esac
    trap - EXIT INT TERM
    rm -rf "$tmpdir"
    unset latest_ver name link tmpfile
}
download_file() {
    if ! _wget -t 5 -c "$link" -O "$tmpfile"; then
        err "\n下载 ${name} 失败.\n"
    fi
}
