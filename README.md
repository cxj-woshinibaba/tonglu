# 通途 TongLu

![Pages](https://github.com/cxj-woshinibaba/tonglu/actions/workflows/pages.yml/badge.svg)
![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)
![Release](https://img.shields.io/github/v/release/cxj-woshinibaba/tonglu)
![Size](https://img.shields.io/badge/size-22KB%20single--file%20zero--dep-green.svg)

![通途社交分享卡](social-preview.png)

> 一个 **22 KB 单文件** 的轻量脚本：让国内的电脑小白可以正常打开 GitHub、Hugging Face 等海外站点。
> 零安装、零依赖 —— Windows 用自带的 PowerShell（`tonglu.ps1`），**macOS / Linux** 用自带的 bash（`tonglu.sh`）。

## 通用网址（发这一个就够了）

**https://cxj-woshinibaba.github.io/tonglu/**

- 📱 **手机（iPhone / 安卓）**：打开即出「打开 GitHub」按钮，一点直达。
- 💻 **电脑**：自动识别 Windows / macOS / Linux，展示对应的一条命令（带复制按钮），运行后常驻后台。
- 🤖 **给 AI**：把这个网址（或 [agent.md](agent.md)）发给 AI，它自己会拉起并保持后台运行。

国内很多网络访问 GitHub 时快时慢、甚至打不开。**通途** 帮你自动选一条能通的路：

```
网络能直达      → 直接打开
不能直达        → 自动走本地代理（Clash / v2ray / Steam++ 等）
没代理          → 自动解析最新 IP 写入 hosts（需管理员，写完自检，失败退代理）
都不行          → 切国内镜像（hf-mirror 等）；GitHub 首页无镜像，用 dl/clone 下文件
```

## 快速开始（小白版）

1. 下载本仓库（[Releases](../../releases) 或点绿色按钮 **Code → Download ZIP**）
2. **Windows**：双击 **`通途.bat`**，或直接双击 **`通途.exe`**（同一脚本打包版）—— 自动尝试 直连 / 本地代理 / hosts，都失败会在窗口给出说明（弹一次 UAC 点「是」即可）
   **macOS / Linux**：终端运行 `bash tonglu.sh` ✅

> 下载慢？用镜像下载：`https://gh-proxy.com/https://github.com/cxj-woshinibaba/tonglu/archive/refs/heads/main.zip`

## 给 AI 的用法（Agent / Skill 版）

**全新机器**（什么都没装、从没碰过 GitHub）只需给 AI 下面一行，它会自动下载、拉起后台，此后一直常驻：

```powershell
# Windows（PowerShell 5.1 自带）
irm https://gh-proxy.com/https://raw.githubusercontent.com/cxj-woshinibaba/tonglu/main/tonglu.ps1 -OutFile "$env:TEMP\tonglu.ps1"; powershell -NoProfile -ExecutionPolicy Bypass -File "$env:TEMP\tonglu.ps1" serve
```

```bash
# macOS / Linux
curl -fsSL https://gh-proxy.com/https://raw.githubusercontent.com/cxj-woshinibaba/tonglu/main/tonglu.sh -o /tmp/tonglu.sh && bash /tmp/tonglu.sh serve
```

`serve` 启动后通途**常驻后台**：每 10 分钟刷新一次 hosts（IP 被封自动换新）。之后用户让 AI 下载 GitHub 上任何东西，AI 直接走原地址即可，无需再做任何事。详见 [agent.md](agent.md)。

状态与管理：`status`（支持 `-Json` / `--json`）、`stop`、`doctor`、`reset`。日志在 `~/.tonglu/tonglu.log`（Windows 为 `%USERPROFILE%\.tonglu\`）。

机器可读输出（AI 最爱）：

```powershell
.\tonglu.ps1 github -Mode auto -Json
# {"site":"github","mode":"hosts","hostsWritten":true,"reachable":false,...}
```

```bash
./tonglu.sh github --json --no-open
# {"site":"github","mode":"direct","reachable":true,...}
```

## 命令行用法

Windows（PowerShell 5.1+，系统自带）：

```powershell
.\tonglu.ps1                 # 打通并打开 GitHub（默认）
.\tonglu.ps1 hf              # Hugging Face（自动走 hf-mirror）
.\tonglu.ps1 docker          # Docker Hub
.\tonglu.ps1 npm / pypi      # npm / Python 包
.\tonglu.ps1 doctor          # 网络体检：各站连通性、代理端口、DoH 解析
.\tonglu.ps1 github -Mode proxy   # 强制走本地代理
.\tonglu.ps1 github -NoOpen       # 只打通不打开
.\tonglu.ps1 reset           # 清掉写入 hosts 的条目
.\tonglu.ps1 serve / status / stop   # 常驻后台：启动 / 查状态 / 停止
```

macOS / Linux（bash + curl）：

```bash
./tonglu.sh                  # 打通并打开 GitHub（默认）
./tonglu.sh hf               # Hugging Face（自动走 hf-mirror）
./tonglu.sh doctor           # 网络体检：各站连通性、代理端口、DoH 解析
./tonglu.sh github --mode proxy   # 强制走本地代理
./tonglu.sh github --no-open      # 只打通不打开
./tonglu.sh reset            # 清掉写入 /etc/hosts 的条目
./tonglu.sh serve / status / stop       # 常驻后台：启动 / 查状态 / 停止
```

## 下载加速（Release / raw / clone）

```powershell
.\tonglu.ps1 https://github.com/owner/repo/releases/download/v1.0/app.zip   # 加速下载
.\tonglu.ps1 dl https://github.com/owner/repo/archive/refs/heads/main.zip   # 同上
.\tonglu.ps1 clone owner/repo          # gh-proxy 加速 git clone
```

bash 同理：`./tonglu.sh <release-url>`、`./tonglu.sh dl <url>`、`./tonglu.sh clone owner/repo`。

原理：**自动测速选线** —— 对 4 条线路（直连 / gh-proxy.com / ghfast.top / gh-proxy.net）各发一次 Range 探测取首字节最快者，套上前缀下载，失败自动回退直连。

| 站点 | 直达域名 | 兜底镜像 |
|---|---|---|
| `github` | github.com 等 6 个域名 | gh-proxy.com |
| `hf` | huggingface.co | hf-mirror.com |
| `docker` | registry-1.docker.io 等 | — |
| `npm` | registry.npmjs.org | npmmirror.com |
| `pypi` | pypi.org | 清华 tuna |
| `google` | google.com | — |

## 原理

- **测连通**：curl 真 HTTPS 探测（TLS+证书+HTTP 全链路），不依赖浏览器、不是纯 TCP。
- **解析 IP**：阿里 DoH（`dns.alidns.com`）国内直连拿最新 A 记录，逐个验证 443 可达后写入 `hosts`（Windows 写系统 hosts 并 `ipconfig /flushdns`；macOS/Linux 写 `/etc/hosts`，无 root 时提示 sudo）。
- ** hosts 段有标记** `# TongLu`，`reset` 一键还原，不弄脏系统。
- 全程只用系统自带能力（PowerShell 5.1 / bash + curl），**不装任何东西**。

## 支持的系统

Windows 10 / 11（PowerShell 5.1+，系统自带）→ `tonglu.ps1`；macOS / Linux（bash + curl）→ `tonglu.sh`，功能对齐。

## English

A ~22 KB single-file zero-dependency script (PowerShell `tonglu.ps1` + bash `tonglu.sh`) that makes GitHub, Hugging Face and other overseas sites accessible from mainland China: real HTTPS probes → local proxy → fresh IPs via AliDNS DoH written to `hosts` (self-checked, proxy fallback on failure) → domestic mirrors (GitHub has no homepage mirror; use `dl`/`clone` for files). Double-click `通途.bat` on Windows or run `./tonglu.sh` on macOS/Linux; `serve` keeps it resident in the background (refreshes hosts every 10 min) — one command on a fresh machine, see `agent.md`. Add `-Json` / `--json` for AI agents. One universal URL for everyone (phone + desktop): https://cxj-woshinibaba.github.io/tonglu/ . MIT licensed.

## License

MIT
