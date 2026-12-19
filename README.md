# 通途 TongLu

> 一个 **3 KB** 的轻量脚本：让国内的电脑小白也能像本地一样访问 GitHub、Hugging Face 等海外站点。
> 零安装、零依赖 —— Windows 用自带的 PowerShell（`tonglu.ps1`），**macOS / Linux** 用自带的 bash（`tonglu.sh`）。

国内很多网络访问 GitHub 时快时慢、甚至打不开。**通途** 帮你自动选一条能通的路：

```
网络能直达      → 直接打开
不能直达        → 自动解析最新 IP 写入 hosts（需管理员）
hosts 也不行    → 自动走本地代理（Clash / v2ray / Steam++ 等）
都没有          → 自动切国内镜像（hf-mirror / gh-proxy 等）
```

## 快速开始（小白版）

1. 下载本仓库（[Releases](../../releases) 或点绿色按钮 **Code → Download ZIP**）
2. **Windows**：双击 **`通途.bat`** —— 浏览器自动打开 GitHub ✅
   **macOS / Linux**：终端运行 `bash tonglu.sh` ✅

> 下载慢？用镜像下载：`https://gh-proxy.com/https://github.com/cxj-woshinibaba/tonglu/archive/refs/heads/main.zip`

## 给 AI 的用法（Agent / Skill 版）

把仓库交给任意 AI（Claude Code、Codex、Cursor…），说一句：

```
运行 tonglu.ps1，帮我打开 GitHub
```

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
```

macOS / Linux（bash + curl）：

```bash
./tonglu.sh                  # 打通并打开 GitHub（默认）
./tonglu.sh hf               # Hugging Face（自动走 hf-mirror）
./tonglu.sh doctor           # 网络体检：各站连通性、代理端口、DoH 解析
./tonglu.sh github --mode proxy   # 强制走本地代理
./tonglu.sh github --no-open      # 只打通不打开
./tonglu.sh reset            # 清掉写入 /etc/hosts 的条目
```

## 下载加速（Release / raw / clone）

```powershell
.\tonglu.ps1 https://github.com/owner/repo/releases/download/v1.0/app.zip   # 加速下载
.\tonglu.ps1 dl https://github.com/owner/repo/archive/refs/heads/main.zip   # 同上
.\tonglu.ps1 clone owner/repo          # gh-proxy 加速 git clone
```

bash 同理：`./tonglu.sh <release-url>`、`./tonglu.sh dl <url>`、`./tonglu.sh clone owner/repo`。

原理：给 URL 套 `https://gh-proxy.com/` 前缀，失败自动回退直连。

| 站点 | 直达域名 | 兜底镜像 |
|---|---|---|
| `github` | github.com 等 6 个域名 | gh-proxy.com |
| `hf` | huggingface.co | hf-mirror.com |
| `docker` | registry-1.docker.io 等 | — |
| `npm` | registry.npmjs.org | npmmirror.com |
| `pypi` | pypi.org | 清华 tuna |
| `google` | google.com | — |

## 原理

- **测连通**：TCP 443 握手（2.5 秒超时），不依赖浏览器。
- **解析 IP**：阿里 DoH（`dns.alidns.com`）国内直连拿最新 A 记录，逐个验证 443 可达后写入 `hosts`（Windows 写系统 hosts 并 `ipconfig /flushdns`；macOS/Linux 写 `/etc/hosts`，无 root 时提示 sudo）。
- ** hosts 段有标记** `# TongLu`，`reset` 一键还原，不弄脏系统。
- 全程只用系统自带能力（PowerShell 5.1 / bash + curl），**不装任何东西**。

## 支持的系统

Windows 10 / 11（PowerShell 5.1+，系统自带）→ `tonglu.ps1`；macOS / Linux（bash + curl）→ `tonglu.sh`，功能对齐。

## English

A ~3 KB zero-dependency script (PowerShell `tonglu.ps1` + bash `tonglu.sh`) that makes GitHub, Hugging Face and other overseas sites accessible from mainland China: TCP probes → fresh IPs via AliDNS DoH written to `hosts` → local proxy fallback → domestic mirror fallback. Double-click `通途.bat` on Windows or run `./tonglu.sh` on macOS/Linux; add `-Json` / `--json` for AI agents. MIT licensed.

## License

MIT