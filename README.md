# AiMi

```bash
modprobe tcp_bbr
sysctl net.ipv4.tcp_available_congestion_control
```

```bash
bash <(curl -Ls https://raw.githubusercontent.com/QDwbd/AiMi/main/install.sh)
```
```bash
bash <(wget -qO- -o- https://github.com/QDwbd/AiMi/raw/main/install.sh)
```

AiMi 是一个 [sing-box](https://sing-box.sagernet.org/) 一站式管理脚本：在服务器上安装 sing-box 核心，并用一条命令完成节点的添加、修改、删除、查看、中转、证书申请、DNS 设置和升级卸载。装好之后，日常管理基本只用 `AiMi` 一个命令。

- 项目地址：https://github.com/QDwbd/AiMi
- 反馈问题：https://github.com/QDwbd/AiMi/issues

## 目录

- [1. 项目简介](#1-项目简介)
- [2. 安装](#2-安装)
- [3. 快速上手](#3-快速上手)
- [4. 命令详解](#4-命令详解)
- [5. 节点命名规则](#5-节点命名规则)
- [6. 配置文件位置](#6-配置文件位置)
- [7. 常见问题](#7-常见问题)
- [8. 卸载](#8-卸载)
- [9. 备份恢复与安全说明](#9-备份恢复与安全说明)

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
| AnyTLS | AnyTLS 协议（需核心 >= 1.12.0） |
| Mixed | HTTP + SOCKS 混合入站 |
| Snell | Snell 协议（版本 5 或 6，需核心 >= 1.14.0） |
| ShadowTLS | ShadowTLS 协议（版本 1/2/3，需内层协议） |
| Naive | Naive 协议（必须用受信任证书） |

另有 Direct 入站转发（`AiMi add direct [port] [remote_addr] [remote_port]`，不在上面 25 种协议列表里）。除此之外还支持：中转节点、TLS 节点自动配 [Caddy](https://caddyserver.com/) 反代并申请受信任证书、DNS 设置、核心 / 脚本 / Caddy 更新、日志查看、BBR 优化。

### 协议参数速查

| 类别 | add 参数顺序 | 说明 |
| --- | --- | --- |
| `*TLS`（WS/H2/HTTPUpgrade） | `[host] [uuid/密码] [/path]` | 配 Caddy 反代，host 必填 |
| trojan / hy2 / anytls | `[port] [pass] [domain]` | domain 可选，给了申请受信任证书 |
| tuic | `[port] [uuid] [domain]` | 同上 |
| reality / rh2 | `[port] [uuid] [sni]` | 无需域名证书 |
| ss | `[port] [password] [method]` | 2022 方法密码有格式要求 |
| socks / mixed | `[port] [username] [password]` | |
| naive | `[port] [username] [password] [domain]` | domain 必须 |
| snell | `[port] [psk] [version]` | 版本 5/6，需核心 >= 1.14 |
| shadowtls | `[port] [pass] [ver] [shake]` | 版本 1/2/3 |
| direct | `[port] [remote_addr] [remote_port]` | 无分享链接、不支持 client |

参数写 `auto` 表示自动生成；不写参数会逐项询问。

## 2. 安装

### 2.1 环境要求

- 必须用 root 用户执行安装；日常管理命令（add/change/del/update/uninstall 等）也要 root，只读命令（help/version/status/info/url）可非 root。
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
bash install.sh -l
```

注意克隆后要用 `-l` 才是用本地文件安装；不带 `-l` 会从网上下载脚本包，本地改动不会生效。

安装脚本会并行下载 sing-box（默认最新版）、AiMi 脚本和 [jq](https://jqlang.org/)（本机没有时才下载），安装 wget / tar 依赖，打开系统 NTP 时间同步，写入 systemd 服务，默认开启 BBR（内核支持时），最后自动添加一个 VLESS-REALITY 节点。安装失败时直接报安装失败，不再回滚。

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
| 管理命令 | `AiMi`（`/usr/local/bin/AiMi` 软链，另在 `.bashrc` 里有同名 alias；还有中文软链 `万物`，两个都能用） |
| sing-box 二进制 | `/etc/sing-box/bin/sing-box` |
| 脚本目录 | `/etc/sing-box/sh/`（`AiMi.sh` 与 `src/`） |
| 节点配置目录 | `/etc/sing-box/conf/` |
| 主配置文件 | `/etc/sing-box/config.json` |
| systemd 服务 | `sing-box.service`（开机自启） |
| 日志目录 | `/var/log/sing-box/` |
| jq | 本机已有则用本机的；没有时下载到 `/usr/bin/jq` |
| 自签证书 | `/etc/sing-box/bin/tls.cer`、`/etc/sing-box/bin/tls.key`（需要时才生成，没有域名时 TLS 类节点用它） |

装完直接敲 `AiMi` 就能用。安装结束时已经自动建好一个 VLESS-REALITY 节点，用 `AiMi info` 就能看到它的信息和分享链接。

## 3. 快速上手

### 3.1 打开交互主菜单

不带任何参数执行 `AiMi`，进入交互主菜单，做完一项会自动回到菜单：

```
AiMi
```

主菜单共 11 项：添加配置、添加中转节点、更改配置、查看配置、删除配置、运行管理、更新、卸载、帮助、其他、关于。其中“其他”里有启用 BBR、查看日志、测试运行、重装脚本、设置 DNS。做完一项一般会自动回到菜单（卸载、重装会退出；菜单里直接按回车也退出）。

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

把 `AiMi url` 输出的链接粘贴到客户端（v2rayNG、sing-box、Shadowrocket 等）就能导入使用。Snell、ShadowTLS、Direct 没有分享链接，`url` 会报错，这类节点用 `AiMi client` 生成客户端配置或手动填写。

### 3.4 生成客户端配置

```bash
AiMi client VLESS-REALITY-443
```

输出一份 sing-box 客户端配置 JSON（含 dns/route 与出站，合并时要一并带上 dns/route）。Direct 节点不支持生成客户端配置。客户端 sing-box 版本需支持对应协议：Naive 需 >= 1.13.0，Snell 需 >= 1.14.0，其余协议按客户端实际支持情况。

## 4. 命令详解

下面按 `AiMi help` 里的分组逐条说明。每条命令的第一个词就是子命令名，节点名用的是第 5 节讲的命名规则生成的文件名（不带 `.json` 也可以，脚本会按名字子串、不分大小写查找配置；匹配到多个时一般列出来让选，`ddel` 须能唯一匹配否则跳过，`relay` 匹配到多个会报错）。

约定：`[ ]` 里是可选参数，`auto` 表示自动生成（随机端口、随机 UUID、随机密码等）。

### 4.1 基本

| 命令 | 说明 | 例子 |
| --- | --- | --- |
| `v, version` | 显示当前版本：sing-box 版本 / AiMi 脚本版本（装了 Caddy 时还有 Caddy 版本） | `AiMi version` |
| `ip` | 返回当前主机的 IP（先查公网出口 IP，查不到时用本机网卡 IP） | `AiMi ip` |
| `pbk` | 生成一对 Reality 密钥（同等于 `AiMi generate reality-keypair`） | `AiMi pbk` |
| `get-port` | 返回一个可用的随机端口（445–65535 之间，未被占用） | `AiMi get-port` |
| `ss2022 [method]` | 返回一个可用于 Shadowsocks 2022 加密方式的密码；`2022-blake3-aes-128-gcm` 的密钥更短，须带方法名 | `AiMi ss2022`、`AiMi ss2022 2022-blake3-aes-128-gcm` |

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
AiMi add ws 10086        # VMess-WS（没有 vmess 这个别名）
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

- 带域名的 TLS 节点（`*TLS`，参数是 `[host] [uuid] [/path]`，不是端口）会配 Caddy 反代；末尾加域名的 `trojan` / `hysteria2` / `tuic` / `anytls` / `naive` 会申请受信任证书。没装 Caddy 时会自动装；域名必须已解析到本机 IP，且 80 / 443 端口能从公网访问，否则证书申请失败（见 7.7）。
- 没给域名时，`trojan` / `hysteria2` / `tuic` / `anytls` / `naive` 这类 TLS 节点用自签证书公网监听，客户端要跳过证书校验才能连；其余协议（Reality、Shadowsocks、Socks 等）不用自签证书。
- Naive 必须给域名：命令行不给会直接报错，主菜单里添加时会询问域名。
- Shadowsocks 用 2022 系列加密方式时，密码必须符合格式要求，不符合会警告并自动换一个可用密码；也可以先用 `AiMi ss2022` 生成。
- `gen` 命令和 `add` 参数一样，但只显示生成的 JSON，不创建文件（见 4.6）。

**`cert [domain]` —— 申请 / 复用受信任证书**

```bash
AiMi cert example.com
```

先看 Caddy 的证书目录里有没有该域名未过期的证书，有就直接复用并显示到期时间；没有（或已过期）就自动装 Caddy（如果还没装）并申请，最长等 60 秒。该域名已有 Caddy 站点（比如 TLS 节点的反代站点）时不会覆盖站点，只重启 Caddy 触发证书申请/续期；没有站点时才新建一个伪装站来申请。申请失败时会提示检查：域名是否已解析到本机 IP、80 与 443 端口是否可从公网访问、Caddy 是否正常运行。

**`relay [name] [args...]` —— 添加中转**

独立中转的入站协议只支持 Hysteria2、Trojan、TUIC、Shadowsocks 四种：

```bash
AiMi relay                  # 交互式新建一个独立中转节点
AiMi relay Trojan-443       # 给已有的 Trojan-443 节点加上中转（指定节点则直接修改它）
AiMi relay Trojan-443 落地地址 落地端口 落地密码   # 参数也可直接给，之后仍会逐项确认
AiMi relay 落地地址 落地端口 落地密码              # 首参不是已有节点名时，作落地地址新建独立中转
```

独立中转节点的配置文件名是 `协议-Relay-端口.json`，例如 `Trojan-Relay-8443.json`；给已有节点加中转不改文件名，中转出站写进该节点自己的配置文件。已有节点协议不是上面四种时，中转协议默认用 Hysteria2。

> 注意：中转的落地地址/端口/密码没有 `change` 改项；要改落地参数，对该节点重新运行 `AiMi relay 节点名 新落地地址 新端口 新密码` 即可替换旧中转，不用删节点。节点入站参数仍可 `change`，中转出站会被保留。

**`c, change [name] [option] [args... | auto]` —— 更改配置**

见 4.3。

**`d, del [name]` —— 删除配置**

```bash
AiMi del Trojan-443
```

> 注意：命令行 `del` 没有二次确认，执行就删，该节点的 `.bak` 备份也一并删除，删除后无法恢复；主菜单里删除会先确认：回车删除，输入 `n` 取消。

**`i, info [name]` —— 查看配置**

```bash
AiMi info
AiMi info VLESS-REALITY-443
```

显示节点信息（协议、地址、端口、UUID、传输方式、密码等）和分享链接（Snell、ShadowTLS、Direct 无分享链接，会显示手动填写提示）。不给名字时列出全部节点供选择。

**`client [name]` —— 生成 sing-box 客户端配置**

```bash
AiMi client VLESS-REALITY-443
```

输出该节点的 sing-box 客户端 JSON（含 dns/route 与出站，合并时要一并带上 dns/route）。客户端版本需支持对应协议：Naive 需 >= 1.13.0，Snell 需 >= 1.14.0。不支持生成客户端配置的节点会报错。

**`url [name]` —— 只显示分享链接（Snell、ShadowTLS、Direct 无链接，会报错）**

```bash
AiMi url Trojan-443
```

**`log` —— 查看日志**

```bash
AiMi log       # 实时跟踪 /var/log/sing-box/access.log，按 Ctrl+C 退出
AiMi logerr    # 只看报错行（ERROR / WARN / FATAL / PANIC）
```

### 4.3 更改：`change` 的子项（`full` 加 13 种单项）

`change` 有两种写法，效果一样：

```bash
AiMi change VLESS-REALITY-443 id 新uuid
```
```bash
AiMi passwd Hysteria2-443 新密码
```

第二种是快捷写法：第一个参数不是已知命令时，脚本会把它当成 `change` 的子项来执行。子项如下：

| 子项 | 说明 | 例子 |
| --- | --- | --- |
| `full` | 更改多个参数（按原协议重新走一遍添加流程） | `AiMi change VLESS-REALITY-443 full` |
| `new` | 更改协议 | `AiMi change Hysteria2-443 new` |
| `port` | 更改端口 | `AiMi port Hysteria2-443 8443` / `AiMi port Hysteria2-443 auto` |
| `host` | 更改域名（仅限已有域名的 `*TLS` 节点） | `AiMi host VLESS-WS-TLS-example.com new.example.com` |
| `path` | 更改路径（仅限有路径的节点） | `AiMi path VLESS-WS-TLS-example.com /newpath` |
| `passwd`（别名 `pass`、`password`） | 更改密码 | `AiMi passwd Hysteria2-443 新密码` / `AiMi passwd Hysteria2-443 auto` |
| `id`（别名 `uuid`） | 更改 UUID | `AiMi id VLESS-REALITY-443 新UUID` / `AiMi id VLESS-REALITY-443 auto` |
| `method`（别名 `ssm`、`ss-method`、`ss_method`） | 更改加密方式（仅限 Shadowsocks） | `AiMi method Shadowsocks-8388 aes-256-gcm` / `AiMi method Shadowsocks-8388 auto` |
| `door-addr`（别名 `dda`、`door_addr`） | 更改目标地址（仅限 Direct / 入站转发节点） | `AiMi dda Direct-8080 1.2.3.4` |
| `door-port`（别名 `ddp`、`door_port`） | 更改目标端口（仅限 Direct / 入站转发节点） | `AiMi ddp Direct-8080 9090` |
| `key`（别名 `publickey`、`privatekey`） | 更改密钥（仅限 Reality 节点） | `AiMi key VLESS-REALITY-443 新私钥 新公钥` / `AiMi key VLESS-REALITY-443 auto` |
| `sni`（别名 `servername`、`servernames`） | 更改 serverName（仅限 Reality 节点） | `AiMi sni VLESS-REALITY-443 www.example.com` / `AiMi sni VLESS-REALITY-443 auto` |
| `web`（别名 `proxy-site`） | 更改伪装网站（需要 Caddy 站点配置存在） | `AiMi web VLESS-WS-TLS-example.com example.org` |
| `user`（别名 `username`） | 更改用户名（仅限 Socks / Mixed / Naive 节点） | `AiMi user Socks-1080 新用户名` |

重点说明：

- **改密码**：`AiMi passwd 节点名 新密码`，想随机生成就用 `auto`：`AiMi passwd 节点名 auto`。Shadowsocks 节点用 `auto` 时生成的是 SS2022 格式的随机密码，其他协议生成随机 UUID 当密码。
- **改端口**：`AiMi port 节点名 新端口`，想随机挑个空闲端口就用 `auto`：`AiMi port 节点名 auto`。带域名且装了 Caddy 的节点，改端口实际改的是 Caddy 对外监听的 HTTPS 端口；不带域名的节点改的是 sing-box 的监听端口。带域名但没装 Caddy 的节点不支持改端口。
- **改密钥**：`auto` 会重新生成一对密钥；手动给必须同时给私钥和公钥，且两者不能相同，脚本会先校验再写入。
- **改完自动生效**：改完会自动重建配置并重启服务（改伪装网站、带域名节点改端口只重启 Caddy），不用手动重启；除改伪装网站外，新的节点信息和分享链接会直接显示出来。
- **改端口 / 改域名后文件名一般会跟着变**（见第 5 节），旧文件删掉、写个新的；例外是带域名且装了 Caddy 的节点改端口，改的是 Caddy 对外 HTTPS 端口，文件名不变。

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
AiMi dns set local  # 用本地解析
AiMi dns none       # 清空 DNS 设置
```

自定义地址支持 `udp` / `tcp` / `tls` / `https` / `quic` / `h3` 等写法，也支持 `地址:端口`、裸 IPv6 和 IPv6 方括号带端口（例如 `tls://[2606:4700:4700::1111]:853`）；DoH / DoH3 不写路径时默认补 `/dns-query`。别名 `1111` / `8888` / `google` / `cloudflare` / `nosex` 与 `11` / `88` / `gg` / `cf` / `family` 等价，`set` 后面也可以用别名。sing-box 版本 >= 1.13 时自动用新版 DNS 配置格式（旧格式 1.14 已移除，更新核心/fix-config.json 时会自动迁移），第一个自定义服务器同时设为默认 DNS（`dns.final`）和出站域名解析（`route.default_domain_resolver`）；旧版格式以第一个服务器为默认。设置时会清掉残留的 `dns.rules`（新版格式同时重设 `dns.final`，旧版格式清掉 `dns.final`），非法地址直接报错、不写配置。直接写地址必须带 `set`（如 `AiMi dns set 1.1.1.1`），多余参数会报错。

改完 DNS 会自动重启 sing-box，重启成功才报“已更新”，失败会提示检查。

**`dd, ddel [name...]` —— 删除多个配置**

```bash
AiMi ddel Trojan-443 VLESS-REALITY-8443
AiMi dd Trojan-443 VLESS-REALITY-8443
```

和命令行 `del` 一样没有二次确认，每个节点的 `.bak` 备份也一并删除，删除后无法恢复。每个名字须能唯一匹配到一个配置，匹配到多个时会跳过该名字。

**`fix [name]` —— 修复一个配置**

```bash
AiMi fix Trojan-443
```

按原参数把指定节点全量重建一遍，节点配置文件损坏或手动改乱时用。

**`fix-all` —— 修复全部配置**

```bash
AiMi fix-all
```

把全部节点逐个全量重建，结束只重启一次服务。

**`fix-caddyfile` —— 重建 Caddyfile**

```bash
AiMi fix-caddyfile
```

重新生成 `/etc/caddy/Caddyfile`（关 admin、定 http / https 端口、引入站点配置），并重启 Caddy。需要已装 Caddy。

**`fix-config.json` —— 重建主配置**

```bash
AiMi fix-config.json
```

重新生成 `/etc/sing-box/config.json` 并重启 sing-box；已有主配置能正常解析时，其中的 dns / route / ntp / outbounds 会被保留，只重建其余部分。主配置被改坏时用。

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

已经是最新版会提示无需更新；指定版本与当前相同也提示无需更新，指定旧版本则会降级。更新核心或 Caddy 后会自动重启对应服务（核心更新后旧 DNS 格式迁移失败时不重启，见提示）；更新脚本下次运行才生效，不重启服务。`AiMi update sh [ver]`、`AiMi update caddy [ver]` 同样可指定版本。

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

先试着用 systemctl 启动 sing-box（和 Caddy，如果装了）：已经在运行就跳过并提示，启动成功也只提示通过；只有启动失败时才前台运行核心打印报错输出。配置改坏、服务起不来时用它看报错。

**`reinstall` —— 重装脚本**

```bash
AiMi reinstall
```

先走卸载流程（回车默认卸载，输入 `n` 取消；装了 Caddy 时回车只卸载 sing-box，输入 `2` 连 Caddy 一起卸），删掉 `/etc/sing-box` 全部节点配置，再用脚本目录里的 `install.sh` 重新安装（要求该文件还在）。想保留节点配置的先备份 `conf` 目录。重装后会退出当前命令。

### 4.6 测试

| 命令 | 说明 | 例子 |
| --- | --- | --- |
| `debug [name]` | 显示指定节点的 debug 信息（解析后的全部变量），仅供参考。输出里带 `*uuid`、`*password`、`*host`、`*key` 的是敏感值，复制分享前要改写 | `AiMi debug Trojan-443` |
| `gen [...]` | 和 `add` 一样的参数，但只显示生成的 JSON 内容，不创建文件，测试用 | `AiMi gen reality` |
| `no-auto-tls [...]` | 和 `add` 一样，但禁止自动配置 TLS，仅用于 `*TLS` / anytls / snell / shadowtls / naive，参数里不能再带域名 | `AiMi no-auto-tls VLESS-WS-TLS` |

### 4.7 其他

| 命令 | 说明 | 例子 |
| --- | --- | --- |
| `bbr` | 启用 BBR 优化。要求内核版本 4.9+ 或 5.x+；先检查内核是否支持 BBR，运行时用 `sysctl -w` 设为 bbr + fq 并校验生效，再写 `/etc/sysctl.d/99-zz-aimi-bbr.conf` 持久化 | `AiMi bbr` |
| `bin [...]` | 直接运行 sing-box 命令 | `AiMi bin help`、`AiMi bin check -c /etc/sing-box/config.json` |
| `check` / `format` / `generate` / `merge` / `rule-set` / `run` / `tools` | 透传同名 sing-box 自带命令（其余 sing-box 命令用 `AiMi bin ...`） | `AiMi generate uuid`、`AiMi generate reality-keypair`、`AiMi run` |
| `h, help` | 显示帮助界面；后面跟命令名可以只查那条的帮助 | `AiMi help`、`AiMi help add`、`AiMi help passwd` |

> 不带任何参数执行 `AiMi` 会进入交互主菜单；`AiMi help` 后面跟 `api`、`x25519`、`tls`、`run`、`uuid`、`version` 时，直接显示 sing-box 自带的对应帮助，跟其他命令名时只显示帮助里对应的行。注意 `AiMi version` 显示的是 AiMi 自己的版本信息，不是 sing-box 的 `version` 命令。

## 5. 节点命名规则

每个节点对应 `/etc/sing-box/conf/` 下的一个 `.json` 文件，文件名就是节点名。名字是按规则自动拼出来的，不是用户起的：

| 情况 | 规则 | 例子 |
| --- | --- | --- |
| `*TLS` 节点（域名是节点主机名） | `协议-域名.json` | `VLESS-WS-TLS-example.com.json`、`Trojan-WS-TLS-example.com.json` |
| 无域名 | `协议-端口.json` | `Trojan-443.json`、`VLESS-REALITY-8443.json`、`Shadowsocks-8388.json`、`Direct-8080.json` |
| 独立中转节点 | `协议-Relay-端口.json` | `Trojan-Relay-8443.json`、`Hysteria2-Relay-443.json` |

几点说明：

- 协议名用的是第 1 节协议列表里的完整写法，例如 `VLESS-WS-TLS`、`Shadowsocks`、`Hysteria2`。
- `trojan` / `hysteria2` / `tuic` / `anytls` / `naive` 末尾加的域名只是用来申请受信任证书，不进文件名，这类节点仍按 `协议-端口.json` 命名，例如带域名的 Trojan 仍是 `Trojan-443.json`，不是 `Trojan-example.com.json`。
- 配置文件里的 inbound `tag` 和文件名保持一致（带 `.json`）。给已有节点加中转不改文件名。
- **改端口或改域名后，文件名一般会跟着变**：先写好新文件，再删掉旧文件。所以 `AiMi port Trojan-443 8443` 执行完，节点名就变成 `Trojan-8443`，之后要用新名字来操作它。例外：带域名且装了 Caddy 的 `*TLS` 节点改端口改的是 Caddy 对外 HTTPS 端口，文件名不变。
- 不要直接改文件名，改了文件名和文件里的 `tag` 就对不上了；改名、改端口、改域名都用 `change` 命令。
- 用名字操作节点时可以只写一部分，脚本会按名字子串、不分大小写查找匹配的配置；有多个匹配时一般让选一个（`ddel` 须唯一匹配否则跳过，`relay` 匹配到多个会报错）。

## 6. 配置文件位置

| 内容 | 位置 |
| --- | --- |
| 节点配置（每个节点一个 `.json`） | `/etc/sing-box/conf/` |
| 主配置文件 | `/etc/sing-box/config.json` |
| sing-box 二进制 | `/etc/sing-box/bin/sing-box` |
| AiMi 脚本 | `/etc/sing-box/sh/`（`AiMi.sh` 与 `src/`） |
| 自签证书（无域名 TLS 类节点用，需要时才生成） | `/etc/sing-box/bin/tls.cer`、`/etc/sing-box/bin/tls.key` |
| 日志 | `/var/log/sing-box/access.log` |
| Caddy 二进制 | `/usr/local/bin/caddy` |
| Caddy 主配置 | `/etc/caddy/Caddyfile` |
| Caddy 站点配置（按域名） | `/etc/caddy/QDwbd/*.conf` |
| Caddy 其他站点配置 | `/etc/caddy/sites/*.conf` |
| Caddy 申请的受信任证书 | `$XDG_DATA_HOME/caddy/certificates/`，未设 `XDG_DATA_HOME` 时是 `~/.local/share/caddy/certificates/`（一般是 `/root/.local/share/caddy/certificates/`） |

主配置 `/etc/sing-box/config.json` 由脚本管理（日志、DNS、NTP、出站），不要手工改，改乱了用 `AiMi fix-config.json` 重建（能解析时保留已有 dns / route / ntp / outbounds）。节点配置也不要手工改，改乱了用 `AiMi fix 节点名` 重建。

## 7. 常见问题

### 7.1 改密码 / 改端口后要不要重启？

不用手动重启。`change` 执行完会自动重建配置并重启服务（改伪装网站、带域名节点改端口只重启 Caddy），除改伪装网站外新的分享链接会直接显示出来。用 `AiMi info 节点名` 可以再确认一次。

### 7.2 节点删了能不能恢复？

不能。命令行 `del` / `ddel` 删除没有二次确认（主菜单删除回车删除，输入 `n` 取消），节点文件连同其 `.bak` 备份一并删除，无法找回。删节点前请确认。

### 7.3 证书怎么申请？

两种方式：

1. **加节点时自动申请**：加带域名的 TLS 节点（例如 `AiMi add trojan 443 密码 example.com`）时，脚本会自动装 Caddy（如果还没装），用 Caddy 申请受信任证书；该域名留有 Caddy 站点时，Caddy 会自动续期。
2. **单独申请**：`AiMi cert example.com`。Caddy 证书目录里已有该域名未过期的证书时直接复用，并显示到期时间；没有（或已过期）就申请，最长等 60 秒。该域名已有 Caddy 站点（包括 TLS 节点的反代站点）时不覆盖站点，只重启 Caddy 触发申请/续期；没有站点时才新建伪装站。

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

自定义地址支持 `udp` / `tcp` / `tls` / `https` / `quic` / `h3`，多个用逗号分隔，直接写地址须带 `set`；别名 `1111` / `8888` / `google` / `cloudflare` / `nosex` 与上面的短别名等价。sing-box 版本 >= 1.13 时自动用新版 DNS 配置格式，`AiMi dns set local` 用本地解析。改完自动重启 sing-box，重启成功才报“已更新”。

### 7.5 升级失败怎么办？

先看测试运行的输出定位问题：

```bash
AiMi test
```

再根据情况处理：

- 指定版本重装核心：`AiMi update core v1.11.0`。
- 核心起不来、配置有问题：`AiMi fix-all` 或 `AiMi fix-config.json` 重建主配置。
- 都不行就重装脚本：`AiMi reinstall`。

### 7.6 端口被占用怎么办？

添加或更改端口时，脚本会校验端口是否已被占用，被占用的端口会直接报错（`gen` 只生成 JSON 不校验占用，改端口改到 443 也不校验占用）。不知道用哪个端口时，用 `AiMi get-port` 拿一个空闲端口，或者参数里写 `auto` 让脚本随机挑一个。

### 7.7 加带域名的 TLS 节点时提示 80 / 443 端口被占用

如果 80 或 443 端口已被占用，首次安装 Caddy 时脚本会提示改用随机出来的非标准端口，并让按回车确认是否继续。但要注意：证书首次签发时，CA 的 HTTP-01 / TLS-ALPN-01 验证必须能从公网访问到本机的 80 / 443 端口，非标准端口一般过不了验证、申请不到新证书（已有未过期证书、或公网 80 / 443 能转发到这些端口时除外）。更稳妥的做法是先释放 80 / 443 端口再申请；也可以改用 `no-auto-tls` 方式添加，不走 Caddy 自动配置 TLS：

```bash
AiMi no-auto-tls VLESS-WS-TLS
```

### 7.8 QUIC 传输的节点为什么没有走 Caddy？

`VMess-QUIC` 无法由 Caddy 反代、也无法由 Caddy 终结 TLS，脚本不给它配 Caddy 站点，节点自带自签证书公网监听，客户端需跳过证书校验。这是实现上的限制，不是配置错误。

### 7.9 中转节点改不了怎么办？

中转的落地地址/端口/密码没有 `change` 改项；落地参数要改时，对该节点重新运行 `AiMi relay 节点名 新落地地址 新端口 新密码` 替换旧中转即可，不用删节点。节点入站参数（端口、密码等）仍可 `change`，中转出站会被保留。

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

执行后会确认：回车默认删除，输入 `n` 取消，其他输入也取消。

- 如果装了 Caddy，会让选只卸载 sing-box，还是 sing-box 和 Caddy 一起卸载：回车默认只卸载 sing-box，输入 `2` 连 Caddy 一起卸载，输入 `n` 取消。
- 只卸载 sing-box 时，Caddy 和它的配置、证书会保留。
- 卸载会删除 `/etc/sing-box`（含脚本、节点配置、主配置）、日志目录、`/usr/local/bin/AiMi` 与 `/usr/local/bin/万物` 软链、systemd 服务和 `.bashrc` 里的 `AiMi` alias（`万物` 是软链，不是 alias）。
- 卸载不删 jq、BBR 的 sysctl 配置、NTP 设置和 wget / tar 等系统包；选连 Caddy 一起卸载时才删 Caddy 二进制、`/etc/caddy`、证书数据和 caddy 服务。

> 注意：卸载会删除 `/etc/sing-box` 下的全部节点配置。卸载前如果想保留配置，先把配置目录拷出来，例如：
>
> ```bash
> cp -r /etc/sing-box/conf /root/
> ```

## 9. 备份恢复与安全说明

备份：节点配置在 `/etc/sing-box/conf/`，主配置 `/etc/sing-box/config.json`，Caddy 站点在 `/etc/caddy/`。备份这三处即可：

```bash
cp -r /etc/sing-box/conf /etc/sing-box/config.json /root/backup/
cp -r /etc/caddy /root/backup/
```

恢复：装好 AiMi 后把备份文件拷回原位置，执行 `AiMi fix-all` 校验并重启。配置文件含密码/私钥，权限应为 600，备份文件不要公开分享。

安全说明：分享链接和客户端配置含节点凭据，泄露等于节点被他人使用；删节点会一并删除该节点的 `.bak` 备份；自签证书节点客户端需跳过校验，优先给域名走受信任证书；定期 `AiMi update` 更新核心与脚本。

---

反馈问题：https://github.com/QDwbd/AiMi/issues
