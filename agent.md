# 通途 TongLu · AI 接入指南

> AI 读一遍就懂，无需其他配置。通途 = 一个常驻后台的小守护，让 GitHub / Hugging Face 等海外站点在国内始终可直连。

## 它做什么

每 10 分钟：阿里 DoH 解析海外域名拿最新 IP → 验证 443 可达 → 写入系统 hosts（带 `# TongLu` 标记段）→ 刷新 DNS 缓存。IP 被封或过期自动换新，全程零依赖。

## AI 规则（会话开始时执行一次即可）

1. 本会话首次需要访问 GitHub / HF / raw / clone / 下载海外资源前，先查状态：
   - Windows：`.\tonglu.ps1 status`（新机器先 `irm https://gh-proxy.com/https://raw.githubusercontent.com/cxj-woshinibaba/tonglu/main/tonglu.ps1 -OutFile "$env:TEMP\tonglu.ps1"`）
   - macOS / Linux：`./tonglu.sh status`（新机器：`curl -fsSL https://gh-proxy.com/https://raw.githubusercontent.com/cxj-woshinibaba/tonglu/main/tonglu.sh -o /tmp/tonglu.sh`）
2. 未运行 → 启动常驻：`.\tonglu.ps1 serve` / `./tonglu.sh serve`。之后它一直在后台，无需再管。
   - 注意：serve 写 hosts 需要管理员权限——Windows 会弹 UAC 请用户确认；macOS/Linux 可能弹 sudo 输密码。启动前知会用户一句。stop 同理：守护是提权进程，杀不掉时会自动弹 UAC 提权停止。
3. 之后所有 github.com 等的下载/克隆**直接走原地址**即可；个别失败时兜底：给 URL 套前缀 `https://gh-proxy.com/`。
4. 状态查询/停止/体检：`status`（支持 `-Json` / `--json`）、`stop`、`doctor`、`reset`。

## 全新机器一键拉起（发给 AI 这一行即可）

Windows（PowerShell 5.1 自带）：

```powershell
irm https://gh-proxy.com/https://raw.githubusercontent.com/cxj-woshinibaba/tonglu/main/tonglu.ps1 -OutFile "$env:TEMP\tonglu.ps1"; powershell -NoProfile -ExecutionPolicy Bypass -File "$env:TEMP\tonglu.ps1" serve
```

macOS / Linux：

```bash
curl -fsSL https://gh-proxy.com/https://raw.githubusercontent.com/cxj-woshinibaba/tonglu/main/tonglu.sh -o /tmp/tonglu.sh && bash /tmp/tonglu.sh serve
```

## 通用入口（人也行、手机也行）

发给朋友这一个网址即可：**https://cxj-woshinibaba.github.io/tonglu/**

- iPhone / 安卓：页面自动检测能否直连并给「打开 GitHub」按钮；打不开页面内置后备通道（jsDelivr 浏览 + gh-proxy 下载 ZIP），无需任何配置。
- 电脑：自动按系统显示对应一条命令（带复制），跑完即常驻后台。
- 把该网址交给 AI，AI 按本文件规则自行拉起。