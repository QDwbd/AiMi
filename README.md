# AiMi

AiMi 是一个 sing-box 一站式管理脚本：在服务器上安装 sing-box 核心，并用一条命令完成节点的添加、修改、删除、查看、中转、证书申请、DNS 设置、备份恢复和升级卸载。装好之后，日常管理基本只用 `AiMi` 一个命令。

- 项目地址：https://github.com/QDwbd/AiMi
- 反馈问题：https://github.com/QDwbd/AiMi/issues

## 1. 项目简介

AiMi 围绕 sing-box 核心提供完整的节点管理能力，支持 25 种协议：

| 协议 | 说明 |
| --- | --- |
| TUIC | TUIC 协议 |
| Trojan | Trojan 协议 |
| Hysteria2 | Hysteria2 协议 |
| VMess-WS | VMess + WebSocket |
| VMess-TCP | VMess + TCP |
| VMess-HTTP | VMess + HTTP |
| VMess-QUIC | VMess + QUIC |
| Shadowsocks | Shadowsocks |
| VMess-H2-TLS | VMess + HTTP/2 + TLS |
| VMess-WS-TLS | VMess + WebSocket + TLS |
| VLESS-H2-TLS | VLESS + HTTP/2 + TLS |
| VLESS-WS-TLS | VLESS + WebSocket + TLS |
| Trojan-H2-TLS | Trojan + HTTP/2 + TLS |
| Trojan-WS-TLS | Trojan + WebSocket + TLS |
| VMess-HTTPUpgrade-TLS | VMess + HTTPUpgrade + TLS |
| VLESS-HTTPUpgrade-TLS | VLESS + HTTPUpgrade + TLS |
| Trojan-HTTPUpgrade-TLS | Trojan + HTTPUpgrade + TLS |
| VLESS-REALITY | VLESS + REALITY |
| VLESS-HTTP2-REALITY | VLESS + HTTP/2 + REALITY |
| Socks | SOCKS5 入站 |
| AnyTLS | AnyTLS 协议 |
| Mixed | HTTP + SOCKS 混合入站 |
| Snell | Snell 协议（版本 5 或 6） |
| ShadowTLS | ShadowTLS 协议（版本 1/2/3，需内层协议） |
| Naive | Naive 协议（必须用受信任证书） |

除此之外还支持：中转节点、TLS 节点自动配 Caddy 反代并申请受信任证书、DNS 设置、从 xray / v2ray 脚本导入旧配置、配置备份与恢复、核心 / 脚本 / Caddy 更新、日志查看、BBR 优化。

## 2. 安装

### 2.1 环境要求

- 必须用 root 用户执行安装。
- 系统：Ubuntu / Debian（apt-get）或 CentOS（yum），且有 systemctl。
- 架构：64 位，amd64（x86_64）或 arm64（aarch64 / armv8）。
- 安装过程需要联网，从 GitHub 下载 sing-box、脚本和 jq。

### 2.2 一键安装

```bash
bash <(curl -Ls https://raw.githubusercontent.com/QDwbd/AiMi/main/install.sh)
```
```bash
bash <(wget -qO- -o- https://github.com/QDwbd/AiMi/raw/main/install.sh)
```

也可以先把仓库克隆到本地再安装：

```bash
git clone https://github.com/QDwbd/AiMi.git
cd AiMi
bash install.sh
```

安装脚本会并行下载 sing-box（默认最新版）、AiMi 脚本和 jq（本机没有时才下载），安装 wget / tar 依赖，打开系统 NTP 时间同步，写入 systemd 服务，最后自动添加一个 VLESS-REALITY 节点。安装失败时会自动回滚本次安装已创建的内容（服务、目录、软链、.bashrc 里的 alias），可以干净地重新安装。

> 如果已经装过，再次执行安装脚本会提示已安装。如需重装请用 `AiMi reinstall`。

### 2.3 安装参数

| 参数 | 说明 | 例子 |
| --- | --- | --- |
| `-f, --core-file <路径>` | 用本地已有的 sing-box 压缩包安装，不从网上下载核心 | `bash install.sh -f /root/sing-box-linux-amd64.tar.gz` |
| `-l, --local-install` | 本地安装：用当前目录里的脚本文件安装，不下载脚本包。当前目录必须有 `src/core.sh` 和 `AiMi.sh` | `bash install.sh -l` |
| `-p, --proxy <地址>` | 用代理下载，支持 http / socks5 | `bash install.sh -p http://127.0.0.1:30666` |
| `-v, --core-version <版本>` | 指定 sing-box 版本安装，不拉最新版 | `bash install.sh -v v1.8.13` |
| `-h, --help` | 显示安装帮助 | `bash install.sh -h` |

`-f` 和 `-v` 不能同时用。另外可以用环境变量指定下载镜像：

```bash
GITHUB_MIRROR=https://ghproxy.com/https://github.com bash <(curl -Ls https://raw.githubusercontent.com/QDwbd/AiMi/main/install.sh)
```

- `GITHUB_MIRROR`：替代 `https://github.com` 的下载地址前缀。
- `GITHUB_API_MIRROR`：替代 `https://api.github.com` 的地址前缀。

### 2.4 装完有什么

| 内容 | 位置 |
| --- | --- |
| 管理命令 | `AiMi`（另有中文别名 `万物`，两个都能用） |
| sing-box 二进制 | `/etc/sing-box/bin/sing-box` |
| 脚本目录 | `/etc/sing-box/sh/`（`AiMi.sh` 与 `src/`） |
| 节点配置目录 | `/etc/sing-box/conf/` |
| 主配置文件 | `/etc/sing-box/config.json` |
| systemd 服务 | `sing-box.service`（开机自启） |
| 日志目录 | `/var/log/sing-box/` |
| jq | `/usr/bin/jq`（本机没有时才装） |
| 自签证书 | `/etc/sing-box/bin/tls.cer`、`/etc/sing-box/bin/tls.key`（没有域名时节点用它） |

装完直接敲 `AiMi` 就能用。安装结束时已经自动建好一个 VLESS-REALITY 节点，用 `AiMi info` 就能看到它的信息和分享链接。

## 3. 快速上手

### 3.1 打开交互主菜单

不带任何参数执行 `AiMi`，进入交互主菜单，做完一项会自动回到菜单：

```
AiMi
```

主菜单共 11 项：添加配置、添加中转节点、更改配置、查看配置、删除配置、运行管理、更新、卸载、帮助、其他、关于。其中“其他”里有启用 BBR、查看日志、测试运行、重装脚本、设置 DNS。

### 3.2 添加第一个节点

交互式添加（一步步问端口、密码 / UUID、域名等）：

```bash
AiMi add reality
```

一键添加（`auto` 的位置自动生成：随机端口、随机 UUID、随机密码、随机伪装域名）：

```bash
AiMi add reality auto auto auto
AiMi add trojan auto auto example.com
```

上面第二条的意思是：加一个 Trojan 节点，端口和密码自动生成，域名是 `example.com`，会自动走 Caddy 申请受信任证书。

`add` 支持协议别名，不用每次都打全名，常用的有：

```bash
AiMi add r            # VLESS-REALITY
AiMi add rh2          # VLESS-HTTP2-REALITY
AiMi add ws           # VMess-WS
AiMi add wss          # VMess-WS-TLS
AiMi add ss           # Shadowsocks
AiMi add hy2          # Hysteria2
AiMi add tuic         # TUIC
AiMi add socks        # Socks
AiMi add naive 443 user pass example.com
```

也可以用协议列表里的完整名字，例如 `AiMi add VLESS-WS-TLS`、`AiMi add Trojan-H2-TLS`。

加完节点后，脚本会直接显示节点信息和分享链接。

### 3.3 查看节点和分享链接

```bash
AiMi info                 # 列出节点供选择，显示配置信息和分享链接
AiMi info Trojan-443      # 直接查看指定节点
AiMi url Trojan-443       # 只显示指定节点的分享链接
```

把 `AiMi url` 输出的链接粘贴到客户端（v2rayNG、sing-box、Shadowrocket 等）就能导入使用。

### 3.4 生成客户端配置

```bash
AiMi client VLESS-REALITY-443
```

输出一份 sing-box 客户端配置 JSON（出站部分），需要 sing-box 核心版本 >= 1.13.0。

## 4. 命令详解

下面按 `AiMi help` 里的分组逐条说明。每条命令的第一个词就是子命令名，节点名用的是第 5 节讲的命名规则生成的文件名（不带 `.json` 也可以，脚本会按名字查找配置）。

约定：`[ ]` 里是可选参数，`auto` 表示自动生成（随机端口、随机 UUID、随机密码等）。

### 4.1 基本

| 命令 | 说明 | 例子 |
| --- | --- | --- |
| `v, version` | 显示当前版本：sing-box 版本 / AiMi 脚本版本 / Caddy 版本 | `AiMi version` |
| `ip` | 返回当前主机的公网 IP | `AiMi ip` |
| `pbk` | 生成一对 Reality 密钥（同等于 `AiMi generate reality-keypair`） | `AiMi pbk` |
| `get-port` | 返回一个可用的随机端口（445–65535 之间，未被占用） | `AiMi get-port` |
| `ss2022` | 返回一个可用于 Shadowsocks 2022 加密方式的密码 | `AiMi ss2022` |

### 4.2 一般

**`a, add [protocol] [args... | auto]` —— 添加配置**

交互式添加，不带参数会先让选协议，再一步步问剩下的参数：

```bash
AiMi add
AiMi add reality
```

命令行直接给参数（不同协议要的参数不一样，`AiMi help` 里 `add` 下面有每种协议的参数格式）：

```bash
AiMi add trojan 443 密码 example.com
AiMi add ss 8388 密码 2022-blake3-aes-128-gcm
AiMi add vmess 10086
AiMi add snell 12345 psk 5
AiMi add naive 443 用户名 密码 example.com
```

`auto` 占位自动生成对应的值，适合一键添加：

```bash
AiMi add reality auto auto auto
AiMi add trojan auto auto example.com
AiMi add ss auto auto
```

几点说明：

- 带域名的 TLS 节点（`*TLS`、`naive` 等）会自动装 Caddy（如果还没装）并申请受信任证书；域名必须已解析到本机 IP，且 80 / 443 端口能从公网访问，否则证书申请失败。
- 没给域名时节点用自签证书公网监听，客户端要跳过证书校验才能连。
- Naive 必须给域名，不给会直接报错。
- Shadowsocks 用 2022 系列加密方式时，密码必须符合格式要求，不符合会警告并自动换一个可用密码；也可以先用 `AiMi ss2022` 生成。
- `gen` 命令和 `add` 参数一样，但只显示生成的 JSON，不创建文件（见 4.6）。

**`cert [domain]` —— 申请并复用受信任证书（Caddy 自动续期）**

```bash
AiMi cert example.com
```

先看 Caddy 的证书目录里有没有该域名未过期的证书，有就直接复用并显示到期时间；没有就自动装 Caddy（如果还没装）并申请，最长等 60 秒。申请失败时会提示检查：域名是否已解析到本机 IP、80 与 443 端口是否可从公网访问、Caddy 是否正常运行。

**`relay [name] [args...]` —— 添加中转**

中转只支持 Hysteria2、Trojan、TUIC、Shadowsocks 四种协议：

```bash
AiMi relay                  # 交互式新建一个独立中转节点
AiMi relay Trojan-443       # 给已有的 Trojan-443 节点加上中转（指定节点则直接修改它）
```

中转节点的配置文件名是 `协议-Relay-端口.json`，例如 `Trojan-Relay-8443.json`。

> 注意：中转节点配置不支持 `change` 修改，如需修改请删除后重新添加。

**`c, change [name] [option] [args... | auto]` —— 更改配置**

见 4.3。

**`d, del [name]` —— 删除配置**

```bash
AiMi del Trojan-443
```

> 注意：删除没有二次确认，按回车就删，且删前不会自动备份。删错了只能用之前 `AiMi backup` 的备份恢复（见 4.5 和 7.2）。删节点前建议先 `AiMi backup`。

**`i, info [name]` —— 查看配置**

```bash
AiMi info
AiMi info VLESS-REALITY-443
```

显示节点信息（协议、地址、端口、UUID、传输方式、密码等）和分享链接。不给名字时列出全部节点供选择。

**`client [name]` —— 生成 sing-box 客户端配置**

```bash
AiMi client VLESS-REALITY-443
```

输出该节点的 sing-box 客户端出站 JSON，需要 sing-box 核心版本 >= 1.13.0。不支持的节点会报错。

**`url [name]` —— 只显示分享链接**

```bash
AiMi url Trojan-443
```

**`log` —— 查看日志**

```bash
AiMi log       # 实时跟踪 /var/log/sing-box/access.log，按 Ctrl+C 退出
AiMi logerr    # 只看报错行（ERROR / WARN / FATAL / PANIC）
```

### 4.3 更改：`change` 的 13 种子项

`change` 有两种写法，效果一样：

```bash
AiMi change VLESS-REALITY-443 id 新uuid
```
```bash
AiMi passwd Hysteria2-443 新密码
```

第二种是快捷写法：第一个参数不是已知命令时，脚本会把它当成 `change` 的子项来执行。13 种子项如下：

| 子项 | 说明 | 例子 |
| --- | --- | --- |
| `full` | 更改多个参数（按原协议重新走一遍添加流程） | `AiMi change VLESS-REALITY-443 full` |
| `new` | 更改协议 | `AiMi change Hysteria2-443 new` |
| `port` | 更改端口 | `AiMi port Hysteria2-443 8443` / `AiMi port Hysteria2-443 auto` |
| `host` | 更改域名（仅限已有域名的节点） | `AiMi host VLESS-REALITY-example.com new.example.com` |
| `path` | 更改路径（仅限有路径的节点） | `AiMi path VLESS-WS-TLS-example.com /newpath` |
| `passwd`（别名 `pass`、`password`） | 更改密码 | `AiMi passwd Hysteria2-443 新密码` / `AiMi passwd Hysteria2-443 auto` |
| `id`（别名 `uuid`） | 更改 UUID | `AiMi id VLESS-REALITY-443 新UUID` / `AiMi id VLESS-REALITY-443 auto` |
| `method`（别名 `ssm`、`ss-method`、`ss_method`） | 更改加密方式（仅限 Shadowsocks） | `AiMi method Shadowsocks-8388 aes-256-gcm` / `AiMi method Shadowsocks-8388 auto` |
| `door-addr`（别名 `dda`、`door_addr`） | 更改目标地址（仅限 Direct / 入站转发节点） | `AiMi dda Direct-8080 1.2.3.4` |
| `door-port`（别名 `ddp`、`door_port`） | 更改目标端口（仅限 Direct / 入站转发节点） | `AiMi ddp Direct-8080 9090` |
| `key`（别名 `publickey`、`privatekey`） | 更改密钥（仅限 Reality 节点） | `AiMi key VLESS-REALITY-443 新私钥 新公钥` / `AiMi key VLESS-REALITY-443 auto` |
| `sni`（别名 `servername`、`servernames`） | 更改 serverName（仅限 Reality 节点） | `AiMi sni VLESS-REALITY-443 www.example.com` / `AiMi sni VLESS-REALITY-443 auto` |
| `web` | 更改伪装网站（需要 Caddy 站点配置存在） | `AiMi web VLESS-WS-TLS-example.com example.org` |
| （无快捷名） | 更改 SOCKS 用户名（仅限 Socks / Mixed 节点，交互式输入） | `AiMi change Socks-1080` 后选对应项 |

重点说明：

- **改密码**：`AiMi passwd 节点名 新密码`，想随机生成就用 `auto`：`AiMi passwd 节点名 auto`。Shadowsocks 节点用 `auto` 时生成的是 SS2022 格式的随机密码，其他协议生成随机 UUID 当密码。
- **改端口**：`AiMi port 节点名 新端口`，想随机挑个空闲端口就用 `auto`：`AiMi port 节点名 auto`。带域名且装了 Caddy 的节点，改端口实际改的是 Caddy 对外监听的 HTTPS 端口；不带域名的节点改的是 sing-box 的监听端口。带域名但没装 Caddy 的节点不支持改端口。
- **改密钥**：`auto` 会重新生成一对密钥；手动给必须同时给私钥和公钥，且两者不能相同，脚本会先校验再写入。
- **改完自动生效**：改完会自动重建配置并重启服务（带域名的改端口还会重启 Caddy），新的分享链接直接显示出来，不用手动重启。
- **改端口 / 改域名后文件名会跟着变**（见第 5 节），旧文件删掉、写个新的。

### 4.4 进阶

**`dns [...]` —— 设置 DNS**

```bash
AiMi dns            # 交互式选择
AiMi dns 11         # 1.1.1.1
AiMi dns 88         # 8.8.8.8
AiMi dns gg         # DoH Google（h3://dns.google/dns-query）
AiMi dns cf         # DoH Cloudflare（h3://cloudflare-dns.com/dns-query）
AiMi dns family     # DoH Cloudflare 家庭过滤（h3://family.cloudflare-dns.com/dns-query）
AiMi dns set 1.1.1.1,8.8.8.8   # 自定义，多个用逗号分隔
AiMi dns set https://dns.example.com/dns-query
AiMi dns none       # 清空 DNS 设置
```

自定义地址支持 `udp` / `tcp` / `tls` / `https` / `quic` / `h3` 等写法，也支持 `地址:端口` 和 IPv6 方括号（例如 `tls://[2606:4700:4700::1111]:853`）；DoH / DoH3 不写路径时默认补 `/dns-query`。sing-box 版本 >= 1.14 时自动用新版 DNS 配置格式。

改完 DNS 会自动重启 sing-box，重启成功才报“已更新”，失败会提示检查。

**`dd, ddel [name...]` —— 删除多个配置**

```bash
AiMi ddel Trojan-443 VLESS-REALITY-8443
AiMi dd Trojan-443 VLESS-REALITY-8443
```

和 `del` 一样没有二次确认，批量删之前建议先 `AiMi backup`。

**`fix [name]` —— 修复一个配置**

```bash
AiMi fix Trojan-443
```

按原参数把指定节点全量重建一遍，节点配置文件损坏或手动改乱时用。

**`fix-all` —— 修复全部配置**

```bash
AiMi fix-all
```

执行前先自动备份一次配置，然后把全部节点逐个全量重建，结束只重启一次服务。

**`fix-caddyfile` —— 重建 Caddyfile**

```bash
AiMi fix-caddyfile
```

重新生成 `/etc/caddy/Caddyfile`（关 admin、定 http / https 端口、引入站点配置），并重启 Caddy。需要已装 Caddy。

**`fix-config.json` —— 重建主配置**

```bash
AiMi fix-config.json
```

重新生成 `/etc/sing-box/config.json`（日志、DNS、NTP、出站），并重启 sing-box。主配置被改坏时用。

**`import` —— 导入 xray / v2ray 脚本配置**

```bash
AiMi import
```

扫描 `/etc/xray/conf` 与 `/etc/v2ray/conf` 下的 `.json` 配置，逐个文件、逐个 inbound 导入并重建为 sing-box 节点：

- 只认 xray / v2ray 脚本生成的配置目录，两个都没装会报错。
- 文件名含 kcp / grpc / dynamic / quic 的会被跳过，结束时汇总提示跳过了哪些。
- 一个文件多个 inbound 会全部导入。
- 全部导入成功才删除源文件；部分失败或失败会保留源文件并提示。
- 导入时会先停掉 xray / v2ray 服务，导入后重启 sing-box，涉及 TLS 的还会重启 Caddy，xray / v2ray 也会重新启动。

### 4.5 管理

**`un, uninstall` —— 卸载**

见第 8 节。

**`u, update [core | sh | caddy] [ver]` —— 更新**

```bash
AiMi update                  # 更新 sing-box 核心到最新版
AiMi update core             # 同上
AiMi update core v1.11.0     # 更新核心到指定版本
AiMi update sh               # 更新 AiMi 脚本
AiMi update caddy            # 更新 Caddy
```

已经是最新版会提示无需更新。更新核心或 Caddy 后会自动重启对应服务。更新前建议先 `AiMi backup`。

**`U, update.sh` —— 更新脚本**

```bash
AiMi U
AiMi update.sh
```

和 `AiMi update sh` 一样。

**`s, status` —— 运行状态**

```bash
AiMi status
```

显示 sing-box 和 Caddy（如果装了）的版本与运行状态。

**`start, stop, restart [caddy]` —— 启动、停止、重启**

```bash
AiMi start
AiMi stop
AiMi restart
AiMi restart caddy
AiMi stop caddy
```

启动或重启失败时，会自动执行一次测试运行并打印输出，方便定位问题。

**`t, test` —— 测试运行**

```bash
AiMi test
```

前台运行 sing-box 核心（和 Caddy，如果装了），直接打印运行输出。配置改坏、服务起不来时用它看报错。

**`reinstall` —— 重装脚本**

```bash
AiMi reinstall
```

读取安装脚本重新安装（要求安装脚本还在脚本目录里）。重装后会退出当前命令。

**`backup, bak` —— 备份配置**

```bash
AiMi backup
AiMi bak
```

把节点配置目录和主配置文件打包成 `/etc/sing-box/sh/backup/backup-YYYYMMDD-HHMMSS.tar.gz`（例如 `backup-20261205-193000.tar.gz`），并打印备份路径。

**`restore, rst` —— 恢复配置**

```bash
AiMi restore                                  # 恢复最新的备份
AiMi rst                                      # 同上
AiMi restore backup-20261205-193000.tar.gz    # 恢复指定备份（只给文件名即可）
```

恢复前会先自动备份一次当前配置，再解压恢复，然后重启 sing-box。

### 4.6 测试

| 命令 | 说明 | 例子 |
| --- | --- | --- |
| `debug [name]` | 显示指定节点的 debug 信息（解析后的全部变量），仅供参考。输出里带 `*uuid`、`*password`、`*host`、`*key` 的是敏感值，复制分享前要改写 | `AiMi debug Trojan-443` |
| `gen [...]` | 和 `add` 一样的参数，但只显示生成的 JSON 内容，不创建文件，测试用 | `AiMi gen reality` |
| `no-auto-tls [...]` | 和 `add` 一样，但禁止自动配置 TLS，只用于 `*TLS` 相关协议 | `AiMi no-auto-tls VLESS-WS-TLS` |

### 4.7 其他

| 命令 | 说明 | 例子 |
| --- | --- | --- |
| `bbr` | 启用 BBR 优化。要求内核版本 >= 4.9 或 >= 5.0；先检查内核是否支持 BBR，再写 `/etc/sysctl.conf` 并用 `sysctl -w` 生效，最后校验实际拥塞算法确实是 bbr | `AiMi bbr` |
| `bin [...]` | 直接运行 sing-box 命令 | `AiMi bin help`、`AiMi bin check -c /etc/sing-box/config.json` |
| `[...] [...]` | 兼容绝大多数 sing-box 自带命令 | `AiMi generate uuid`、`AiMi generate reality-keypair`、`AiMi version`、`AiMi run` |
| `h, help` | 显示帮助界面；后面跟命令名可以只查那条的帮助 | `AiMi help`、`AiMi help add`、`AiMi help passwd` |

> 不带任何参数执行 `AiMi` 会进入交互主菜单；`AiMi help` 后面跟 `api`、`x25519`、`tls`、`run`、`uuid`、`version` 时，直接显示 sing-box 自带的对应帮助。

## 5. 节点命名规则

每个节点对应 `/etc/sing-box/conf/` 下的一个 `.json` 文件，文件名就是节点名。名字是按规则自动拼出来的，不是用户起的：

| 情况 | 规则 | 例子 |
| --- | --- | --- |
| 有域名 | `协议-域名.json` | `VLESS-WS-TLS-example.com.json`、`Trojan-example.com.json` |
| 无域名 | `协议-端口.json` | `Trojan-443.json`、`VLESS-REALITY-8443.json`、`Shadowsocks-8388.json` |
| 中转节点 | `协议-Relay-端口.json` | `Trojan-Relay-8443.json`、`Hysteria2-Relay-443.json` |

几点说明：

- 协议名用的是第 1 节协议列表里的完整写法，例如 `VLESS-WS-TLS`、`Shadowsocks`、`Hysteria2`。
- 配置文件里的 inbound `tag` 和文件名保持一致，都是这个名字。
- **改端口或改域名后，文件名会跟着变**：先写好新文件，再删掉旧文件。所以 `AiMi port Trojan-443 8443` 执行完，节点名就变成 `Trojan-8443`，之后要用新名字来操作它。
- 不要直接改文件名，改了文件名和文件里的 `tag` 就对不上了；改名、改端口、改域名都用 `change` 命令。
- 用名字操作节点时可以只写一部分，脚本会按名字查找匹配的配置；有多个匹配时让选一个。

## 6. 配置文件位置

| 内容 | 位置 |
| --- | --- |
| 节点配置（每个节点一个 `.json`） | `/etc/sing-box/conf/` |
| 主配置文件 | `/etc/sing-box/config.json` |
| sing-box 二进制 | `/etc/sing-box/bin/sing-box` |
| AiMi 脚本 | `/etc/sing-box/sh/`（`AiMi.sh` 与 `src/`） |
| 自签证书（无域名节点用） | `/etc/sing-box/bin/tls.cer`、`/etc/sing-box/bin/tls.key` |
| 日志 | `/var/log/sing-box/access.log` |
| 备份文件 | `/etc/sing-box/sh/backup/backup-YYYYMMDD-HHMMSS.tar.gz` |
| Caddy 二进制 | `/usr/local/bin/caddy` |
| Caddy 主配置 | `/etc/caddy/Caddyfile` |
| Caddy 站点配置（按域名） | `/etc/caddy/QDwbd/*.conf` |
| Caddy 其他站点配置 | `/etc/caddy/sites/*.conf` |
| Caddy 申请的受信任证书 | `~/.local/share/caddy/certificates/`（一般是 `/root/.local/share/caddy/certificates/`） |

主配置 `/etc/sing-box/config.json` 由脚本管理（日志、DNS、NTP、出站），不要手工改，改乱了用 `AiMi fix-config.json` 重建。节点配置也不要手工改，改乱了用 `AiMi fix 节点名` 重建。

## 7. 常见问题

### 7.1 改密码 / 改端口后要不要重启？

不用手动重启。`change` 执行完会自动重建配置并重启服务（带域名的改端口还会重启 Caddy），新的分享链接直接显示出来。用 `AiMi info 节点名` 可以再确认一次。

### 7.2 节点删了能不能恢复？

`del` / `ddel` 删除没有二次确认，删前也不会自动备份，删掉的节点文件无法直接找回。恢复只能靠之前 `AiMi backup` 打出来的备份：

```bash
AiMi restore                # 恢复最新的备份
AiMi restore backup-20261205-193000.tar.gz
```

建议：删节点、改配置之前先 `AiMi backup`。`fix-all` 执行前会自动备份一次，但 `del` 不会。

### 7.3 证书怎么申请？

两种方式：

1. **加节点时自动申请**：加带域名的 TLS 节点（例如 `AiMi add trojan 443 密码 example.com`）时，脚本会自动装 Caddy（如果还没装），用 Caddy 申请受信任证书，Caddy 会自动续期。
2. **单独申请**：`AiMi cert example.com`。Caddy 证书目录里已有该域名未过期的证书时直接复用，并显示到期时间；没有就申请，最长等 60 秒。

申请失败时按提示检查三点：域名是否已解析到本机 IP、80 与 443 端口是否能从公网访问、Caddy 是否正常运行（`systemctl status caddy`）。

没有域名的节点用自签证书（`/etc/sing-box/bin/tls.cer`），客户端连接时要跳过证书校验。

### 7.4 DNS 怎么设？

```bash
AiMi dns            # 交互式选择
AiMi dns 11         # 1.1.1.1
AiMi dns 88         # 8.8.8.8
AiMi dns gg         # DoH Google
AiMi dns cf         # DoH Cloudflare
AiMi dns family     # DoH Cloudflare 家庭过滤
AiMi dns set 1.1.1.1,8.8.8.8
AiMi dns none       # 清空
```

自定义地址支持 `udp` / `tcp` / `tls` / `https` / `quic` / `h3`，多个用逗号分隔。sing-box 版本 >= 1.14 时自动用新版 DNS 配置格式。改完自动重启 sing-box，重启成功才报“已更新”。

### 7.5 升级失败怎么办？

先看测试运行的输出定位问题：

```bash
AiMi test
```

再根据情况处理：

- 指定版本重装核心：`AiMi update core v1.11.0`。
- 核心起不来、配置有问题：`AiMi fix-all`（执行前自动备份）或 `AiMi fix-config.json` 重建主配置。
- 都不行就重装脚本：`AiMi reinstall`。
- 升级前先 `AiMi backup`，出问题用 `AiMi restore` 恢复配置。

### 7.6 端口被占用怎么办？

添加或更改端口时，脚本会校验端口是否已被占用，被占用的端口会直接报错。不知道用哪个端口时，用 `AiMi get-port` 拿一个空闲端口，或者参数里写 `auto` 让脚本随机挑一个。

### 7.7 加带域名的 TLS 节点时提示 80 / 443 端口被占用

如果 80 或 443 端口已被占用，首次安装 Caddy 时脚本会提示改用随机出来的非标准端口做自动 TLS，并让按回车确认是否继续。也可以改用 `no-auto-tls` 方式添加，不走 Caddy 自动配置 TLS：

```bash
AiMi no-auto-tls VLESS-WS-TLS
```

### 7.8 QUIC 传输的节点为什么没有走 Caddy？

QUIC 传输无法由 Caddy 反代、也无法由 Caddy 终结 TLS，脚本会跳过 Caddy 站点配置，节点自带自签证书公网监听，客户端需跳过证书校验。这是实现上的限制，不是配置错误。

### 7.9 中转节点改不了怎么办？

中转节点配置不支持 `change`，执行会提示删除后重新添加。先 `AiMi del 中转节点名` 删掉，再 `AiMi relay` 重新建一个。

### 7.10 客户端连不上，先查什么？

按顺序查：

```bash
AiMi status     # 服务在不在运行
AiMi test       # 测试运行，看核心有没有报错
AiMi logerr     # 只看报错日志
AiMi info 节点名  # 确认节点配置和分享链接对不对
```

域名类的节点再确认域名解析到了本机 IP、证书没过期（`AiMi cert 域名` 会显示到期时间）。

## 8. 卸载

```bash
AiMi uninstall
AiMi un
```

执行后会交互确认：

- 如果装了 Caddy，会让选只卸载 sing-box，还是 sing-box 和 Caddy 一起卸载。
- 只卸载 sing-box 时，Caddy 和它的配置、证书会保留。
- 卸载会删除 `/etc/sing-box`（含脚本、节点配置、主配置、备份）、日志目录、`/usr/local/bin/AiMi` 软链、systemd 服务和 `.bashrc` 里的 `AiMi` / `万物` alias。

> 注意：备份文件放在 `/etc/sing-box/sh/backup/` 下，卸载时会一起删掉。卸载前如果想保留配置，先把备份文件拷出来，例如：
>
> ```bash
> cp /etc/sing-box/sh/backup/backup-*.tar.gz /root/
> ```

---

反馈问题：https://github.com/QDwbd/AiMi/issues
