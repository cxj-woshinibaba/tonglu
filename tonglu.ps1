# ============================================================
#  TongLu 通途 v1.4  ——  国内直达 GitHub 等海外站点（dl/clone 自动测速选线）
#  零依赖：只需 Windows 自带 PowerShell 5.1+
#  用法:  .\tonglu.ps1 [站点] [-Mode auto|hosts|proxy|mirror|doctor|reset|serve|status|stop]
#  站点:  github(默认) | hf | docker | npm | pypi | google
#  示例:  .\tonglu.ps1            # 打通并打开 GitHub
#         .\tonglu.ps1 doctor     # 网络体检
#         .\tonglu.ps1 serve      # 常驻后台，每 10 分钟刷新 hosts（AI 接入用）
#         .\tonglu.ps1 status     # 查后台状态 / stop 停
# ============================================================
[CmdletBinding()]
param(
    [Parameter(Position = 0)][string]$Site = "github",
    [Parameter(Position = 1)][string]$Arg2 = "",
    [ValidateSet("auto","hosts","proxy","mirror","doctor","reset","serve","stop","status","serve-loop")]
    [string]$Mode = "auto",
    [switch]$NoOpen,
    [switch]$Json
)
# ---------- 自动测速选线：多条 GitHub 加速线路，只取首字节，谁快用谁 ----------
function Test-UrlFirstByteMs($url, $timeoutMs = 3500) {
    try {
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $req = [System.Net.HttpWebRequest]::Create($url)
        $req.Method = "GET"; $req.Timeout = $timeoutMs; $req.ReadWriteTimeout = $timeoutMs
        $req.AddRange(0, 0)
        $resp = $req.GetResponse(); $resp.Close()
        $sw.Stop(); return $sw.Elapsed.TotalMilliseconds
    } catch { return 1e6 }
}
function Find-FastestRoute {
    $probe = "raw.githubusercontent.com/cxj-woshinibaba/tonglu/main/README.md"
    $routes = @(
        @{ name = "direct"; prefix = "";                          url = "https://$probe" }
        @{ name = "gh-proxy";    prefix = "https://gh-proxy.com/";   url = "https://gh-proxy.com/https://$probe" }
        @{ name = "ghfast";      prefix = "https://ghfast.top/";     url = "https://ghfast.top/https://$probe" }
        @{ name = "gh-proxy.net"; prefix = "https://gh-proxy.net/";  url = "https://gh-proxy.net/https://$probe" }
    )
    $best = $null
    foreach ($r in $routes) {
        $ms = Test-UrlFirstByteMs $r.url
        $r.ms = [math]::Round($ms)
        if ($ms -lt 1e6 -and ($null -eq $best -or $ms -lt $best.ms)) { $best = $r }
    }
    return $best
}

# ---------- 下载加速：tonglu <url> / tonglu dl <url> / tonglu clone owner/repo ----------
$dlUrl = $null; $cloneRepo = $null
if ($Site -eq "dl" -and $Arg2)    { $dlUrl = $Arg2 }
elseif ($Site -eq "clone" -and $Arg2) { $cloneRepo = ($Arg2 -replace '^https://github\.com/','') }
elseif ($Site -match '^(?:dl\s+)?(https?://\S+)$') { $dlUrl = $Matches[1] }
elseif ($Site -match '^clone\s+(?:https://github\.com/)?(\S+)$') { $cloneRepo = $Matches[1] }
if ($dlUrl) {
    $orig = $dlUrl
    $fast = Find-FastestRoute
    if (-not $fast) { $fast = @{ name = "direct"; prefix = "" } }
    $u = if ($orig -match '^https://(gh-proxy\.com|ghfast\.top|gh-proxy\.net)/') { $orig } else { "$($fast.prefix)$orig" }
    # 文件名取 AbsolutePath 末段（自动去掉 ?token= 等 query）
    $fname = ($orig.Split('?')[0].Split('/')[-1])
    $out = if ($fname) { Join-Path (Get-Location) $fname } else { Join-Path (Get-Location) "download.bin" }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    Write-Host ("通途加速下载（测速选线: {0}）:`n  {1}`n  -> {2}" -f $fast.name, $u, $out)
    try { Invoke-WebRequest $u -OutFile $out -UseBasicParsing }
    catch {
        Write-Host "$($fast.name) 线路失败，改直连重试…"
        $u = $orig; Invoke-WebRequest $u -OutFile $out -UseBasicParsing
    }
    $sw.Stop()
    $mb = [math]::Round((Get-Item $out).Length / 1MB, 2)
    Write-Host ("完成: {0} ({1} MB, {2:N1}s, {3:N1} MB/s)" -f $out, $mb, $sw.Elapsed.TotalSeconds, ($mb / [math]::Max($sw.Elapsed.TotalSeconds, 0.1)))
    exit 0
}
if ($cloneRepo) {
    $fast = Find-FastestRoute
    if (-not $fast) { $fast = @{ name = "direct"; prefix = "" } }
    $cu = "$($fast.prefix)https://github.com/$cloneRepo"
    Write-Host ("通途加速克隆（测速选线: {0}）: {1}" -f $fast.name, $cu)
    git clone $cu
    if ($LASTEXITCODE -ne 0) {
        # 清掉半成品目录再直连重试
        Remove-Item ($cloneRepo.Split('/')[-1]) -Recurse -Force -ErrorAction SilentlyContinue
        git clone "https://github.com/$cloneRepo"
    }
    exit $LASTEXITCODE
}
$ErrorActionPreference = "Stop"
$ProgressPreference    = "SilentlyContinue"
$HostsPath = "$env:SystemRoot\System32\drivers\etc\hosts"
$Tag      = "# TongLu"

# ---------- 站点表：域名 -> [直达域名, 镜像域名(可空), 说明] ----------
$Sites = @{
    "github" = @{
        hosts = @("github.com","codeload.github.com","objects.githubusercontent.com",
                  "raw.githubusercontent.com","api.github.com","github.githubassets.com",
                  "avatars.githubusercontent.com","user-images.githubusercontent.com",
                  "camo.githubusercontent.com","media.githubusercontent.com")
        mirror = "https://gh-proxy.com/"   # raw/release/clone 加速前缀
        url = "https://github.com"
        desc = "GitHub 主站"
    }
    "hf" = @{
        hosts = @("huggingface.co")
        mirror = "https://hf-mirror.com"   # 直接换域名
        url = "https://huggingface.co"
        desc = "Hugging Face"
    }
    "docker" = @{
        hosts = @("registry-1.docker.io","auth.docker.io","index.docker.io")
        mirror = ""
        url = "https://hub.docker.com"
        desc = "Docker Hub"
    }
    "npm" = @{
        hosts = @("registry.npmjs.org")
        mirror = "https://registry.npmmirror.com"
        url = "https://www.npmjs.com"
        desc = "npm"
    }
    "pypi" = @{
        hosts = @("pypi.org","files.pythonhosted.org")
        mirror = "https://pypi.tuna.tsinghua.edu.cn"
        url = "https://pypi.org"
        desc = "Python 包"
    }
    "google" = @{
        hosts = @("www.google.com","google.com")
        mirror = ""
        url = "https://www.google.com"
        desc = "Google（实验，线路不稳时走代理/镜像）"
    }
}
$Site = $Site.ToLower()
# 允许 .\tonglu.ps1 doctor / reset 这种单参数用法
if (-not $Sites.ContainsKey($Site) -and @("auto","hosts","proxy","mirror","doctor","reset","serve","stop","status") -contains $Site) {
    $Mode = $Site; $Site = "github"
}
if (-not $Sites.ContainsKey($Site)) {
    Write-Host ("未知站点: {0}。可选: {1}" -f $Site, ($Sites.Keys -join ", "))
    exit 2
}
$S = $Sites[$Site]

# ---------- 工具函数 ----------
function Test-Port($hostName, $port = 443, $timeoutMs = 2500) {
    try {
        $c = New-Object System.Net.Sockets.TcpClient
        $ar = $c.BeginConnect($hostName, $port, $null, $null)
        if (-not $ar.AsyncWaitHandle.WaitOne($timeoutMs)) { $c.Close(); return $false }
        $c.EndConnect($ar); $c.Close(); return $true
    } catch { return $false }
}

# curl.exe：优先 System32 自带（Schannel，--ssl-no-revoke 可用），避开 PATH 里的第三方版本
function Get-CurlExe {
    $sys = Join-Path $env:SystemRoot "System32\curl.exe"
    if (Test-Path $sys) { return $sys }
    $c = Get-Command curl.exe -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    return $null
}

# 真 HTTPS 探测（TLS+证书+HTTP 全链路），不是纯 TCP
function Test-Https($hostName, $timeoutSec = 6) {
    $curl = Get-CurlExe
    if ($curl) {
        & $curl -s -o NUL -m $timeoutSec --ssl-no-revoke "https://$hostName/" 2>$null
        return ($LASTEXITCODE -eq 0)
    }
    try { Invoke-WebRequest "https://$hostName/" -TimeoutSec $timeoutSec -UseBasicParsing | Out-Null; return $true } catch { return $false }
}

# TLS(SNI) 真验证：优先 curl --resolve（真 SNI + 证书校验，与浏览器一致）；无 curl 退回 .NET
function Test-IpHttps($ip, $hostName, $timeoutMs = 2500) {
    $curl = Get-CurlExe
    if ($curl) {
        $sec = [math]::Max(1, [math]::Ceiling($timeoutMs / 1000))
        & $curl -s -o NUL -m $sec --ssl-no-revoke --resolve "${hostName}:443:${ip}" "https://$hostName/" 2>$null
        return ($LASTEXITCODE -eq 0)
    }
    # .NET 兜底：IP 直连证书域名不匹配，临时放行回调，用完恢复
    $oldCb = [System.Net.ServicePointManager]::ServerCertificateValidationCallback
    $oldProto = [System.Net.ServicePointManager]::SecurityProtocol
    try {
        [System.Net.ServicePointManager]::ServerCertificateValidationCallback = { $true }
        [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.SecurityProtocolType]::Tls12
        $req = [System.Net.HttpWebRequest]::Create("https://${ip}/")
        $req.Host = $hostName
        $req.Method = "HEAD"; $req.Timeout = $timeoutMs; $req.ReadWriteTimeout = $timeoutMs
        $resp = $req.GetResponse(); $resp.Close(); return $true
    } catch { return $false }
    finally {
        [System.Net.ServicePointManager]::ServerCertificateValidationCallback = $oldCb
        [System.Net.ServicePointManager]::SecurityProtocol = $oldProto
    }
}

function Resolve-DnsVia($name) {
    # 国内 DoH：阿里 dns.alidns.com，返回 A 记录数组
    foreach ($ep in @("https://dns.alidns.com/resolve?name=$name&type=1",
                      "https://doh.pub/dns-query?name=$name&type=1")) {
        try {
            $r = Invoke-RestMethod $ep -TimeoutSec 5 -Headers @{accept="application/dns-json"}
            $ips = @($r.Answer | Where-Object { $_.type -eq 1 } | ForEach-Object { $_.data })
            if ($ips.Count -gt 0) { return ,$ips }
        } catch { }
    }
    return @()
}

function Test-GithubReachable { return Test-Https "github.com" }

function Find-LocalProxy {
    # 常见本地代理端口：Clash / v2ray / SSR 等（有则用，没有不影响）
    foreach ($p in @(7897,7890,10808,10809,1080,8118,33210)) {
        if (Test-Port "127.0.0.1" $p 800) { return $p }
    }
    return 0
}

function Write-HostsBlock($ipsMap) {
    try {
        $lines = @("")
        $lines += ("{0} TongLu begin {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm"), $Tag)
        foreach ($h in $ipsMap.Keys) { $lines += ("{0}`t{1}" -f $ipsMap[$h], $h) }
        $lines += ("{0} TongLu end {1}" -f $Tag, $Tag)
        $old = ""
        if (Test-Path $HostsPath) { $old = [IO.File]::ReadAllText($HostsPath) }
        $old = ($old -split "`n" | Where-Object { $_ -notmatch [regex]::Escape($Tag) }) -join "`n"
        # UTF-8 无 BOM：不毁 hosts 里原有的中文注释
        [IO.File]::WriteAllText($HostsPath, ($old + ($lines -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))
        return $true
    } catch { return $false }
}

function Remove-HostsBlock {
    if (-not (Test-Path $HostsPath)) { return }
    try {
        $lines = ([IO.File]::ReadAllText($HostsPath) -split "`n") | Where-Object { $_ -notmatch [regex]::Escape($Tag) }
        [IO.File]::WriteAllText($HostsPath, (($lines -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))
        return $true
    } catch { return $false }
}

function Open-Browser($url) {
    if ($NoOpen) { Write-Host ("URL: {0}" -f $url); return }
    Start-Process $url | Out-Null
}

function Is-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    (New-Object Security.Principal.WindowsPrincipal $id).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)
}

# ---------- doctor：体检 ----------
if ($Mode -eq "doctor") {
    $report = [ordered]@{
        github  = Test-Https "github.com"
        api     = Test-Https "api.github.com"
        raw     = Test-Https "raw.githubusercontent.com"
        hf      = Test-Https "huggingface.co"
        localProxy = (Find-LocalProxy)
        admin   = (Is-Admin)
        dns     = (Resolve-DnsVia "github.com")
    }
    if ($Json) { $report | ConvertTo-Json -Depth 4; exit 0 }
    Write-Host "===== 通途体检 ====="
    Write-Host ("github.com 直达 : {0}" -f ($(if($report.github){"通"}else{"不通"})))
    Write-Host ("api.github.com  : {0}" -f ($(if($report.api){"通"}else{"不通"})))
    Write-Host ("raw.githubusercontent: {0}" -f ($(if($report.raw){"通"}else{"不通"})))
    Write-Host ("huggingface.co  : {0}" -f ($(if($report.hf){"通"}else{"不通"})))
    Write-Host ("本地代理端口    : {0}" -f ($(if($report.localProxy){$report.localProxy}else{"无"})))
    Write-Host ("管理员权限      : {0}" -f ($(if($report.admin){"有"}else{"无(写 hosts 需要)"})))
    Write-Host ("阿里 DoH 解析   : {0}" -f ($(if($report.dns.Count){$report.dns -join ", "}else{"失败"})))
    exit 0
}

# ---------- reset：清掉 hosts 里通途写的条目 ----------
if ($Mode -eq "reset") {
    if (Remove-HostsBlock) { Write-Host "已清除 hosts 中通途写入的条目。" }
    else { Write-Host "hosts 无通途条目，或清除需要管理员权限。" }
    exit 0
}

# ---------- serve：常驻后台（AI 接入用） ----------
$TlDir     = Join-Path $env:USERPROFILE ".tonglu"
$TlPidFile = Join-Path $TlDir "tonglu.pid"
$TlLog     = Join-Path $TlDir "tonglu.log"
function Get-TlPid {
    if (Test-Path $TlPidFile) {
        $p = 0
        if ([int]::TryParse((Get-Content $TlPidFile -Raw), [ref]$p) -and $p -gt 0) {
            try { Get-Process -Id $p -ErrorAction Stop | Out-Null; return $p } catch { }
        }
    }
    return 0
}
function Invoke-TlRefresh {
    $map = @{}
    foreach ($h in $S.hosts + @("huggingface.co") | Select-Object -Unique) {
        $ips = Resolve-DnsVia $h
        foreach ($ip in $ips) {
            # 只认真 TLS（SNI+证书），不退回坏 TCP IP
            if (Test-IpHttps $ip $h 2000) { $map[$h] = $ip; break }
        }
    }
    # 主站没过 TLS 就不动旧 hosts（否则会把还能用的 github.com 记录删掉）
    if (-not $map.ContainsKey($S.hosts[0])) {
        Add-Content $TlLog ("{0} refresh: 主站 {1} TLS 未通过，保留旧 hosts" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $S.hosts[0]); return
    }
    if (-not (Write-HostsBlock $map)) {
        Add-Content $TlLog ("{0} refresh: 写 hosts 失败（非管理员？）" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss")); return
    }
    ipconfig /flushdns | Out-Null
    Add-Content $TlLog ("{0} refresh: {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"),
        (($map.Keys | ForEach-Object { "$_->$($map[$_])" }) -join " "))
}
if ($Mode -eq "serve-loop") { while ($true) { Invoke-TlRefresh; Start-Sleep -Seconds 600 }; exit 0 }
if ($Mode -eq "serve") {
    $run = Get-TlPid
    if ($run) { Write-Host "通途已在后台运行（pid $run）。"; exit 0 }
    New-Item -ItemType Directory -Path $TlDir -Force | Out-Null
    if (-not (Is-Admin)) {
        # 非管理员：弹 UAC 提权重跑，避免静默写不进 hosts
        Write-Host "当前非管理员，弹 UAC 请求提权（写 hosts 需要）…"
        try {
            $proc = Start-Process powershell -WindowStyle Hidden -Verb RunAs -PassThru -ArgumentList @(
                "-NoProfile","-ExecutionPolicy","Bypass","-File",('"{0}"' -f $PSCommandPath),"-Mode","serve-loop")
        } catch {
            Write-Host "已取消提权，未启动守护。（写 hosts 需要管理员权限）"
            exit 1
        }
    } else {
        $proc = Start-Process powershell -WindowStyle Hidden -PassThru -ArgumentList @(
            "-NoProfile","-ExecutionPolicy","Bypass","-File",('"{0}"' -f $PSCommandPath),"-Mode","serve-loop")
    }
    Set-Content -Path $TlPidFile -Value $proc.Id
    Write-Host ("通途已启动后台（pid {0}），每 10 分钟刷新一次 hosts。日志: {1}" -f $proc.Id, $TlLog)
    exit 0
}
if ($Mode -eq "status") {
    $run = Get-TlPid
    if ($run) {
        $last = if (Test-Path $TlLog) { [string](Get-Content $TlLog -Tail 1) } else { "" }
        if ($Json) { @{ running = $true; pid = $run; last = $last } | ConvertTo-Json }
        else { Write-Host "通途: 后台运行中（pid $run）"; Write-Host "最近刷新: $last" }
    } else {
        if ($Json) { @{ running = $false } | ConvertTo-Json }
        else { Write-Host "通途: 未运行。启动: .\tonglu.ps1 serve" }
    }
    exit 0
}
if ($Mode -eq "stop") {
    $run = Get-TlPid
    if (-not $run) { Remove-Item $TlPidFile -ErrorAction SilentlyContinue; Write-Host "通途未在运行。"; exit 0 }
    Stop-Process -Id $run -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 800
    $alive = $true
    try { Get-Process -Id $run -ErrorAction Stop | Out-Null } catch { $alive = $false }
    if ($alive) {
        # 守护是管理员提权起的（serve 走 RunAs），普通权限杀不掉 → 提权重跑 stop
        Write-Host "守护进程仍在（管理员提权运行），请求提权停止…"
        try {
            Start-Process powershell -WindowStyle Hidden -Verb RunAs -ArgumentList @(
                "-NoProfile","-ExecutionPolicy","Bypass","-File",('"{0}"' -f $PSCommandPath),"-Mode","stop") | Out-Null
            # 等 UAC 点「是」+ 子进程停掉守护，最多轮询 15 秒再下结论
            $deadline = (Get-Date).AddSeconds(15)
            while ((Get-Date) -lt $deadline) {
                Start-Sleep -Milliseconds 500
                try { Get-Process -Id $run -ErrorAction Stop | Out-Null } catch { $alive = $false; break }
            }
        } catch { Write-Host "UAC 被取消，守护仍在（pid $run）。" }
    }
    if (-not $alive) {
        Remove-Item $TlPidFile -ErrorAction SilentlyContinue
        Write-Host "已停止后台通途。（hosts 里的通途条目保留，想一并清掉运行: tonglu reset）"
    } else {
        Write-Host "警告: 进程 $run 仍在运行，pid 文件保留，可稍后再试: tonglu stop"
    }
    exit 0
}

# ---------- 兜底：GitHub 无网页镜像（前缀只加速文件），不拿 gh-proxy 首页糊弄 ----------
function Show-Fallback {
    if ($Site -eq "github") {
        if (-not $Json) {
            Write-Host "[GitHub] 无网页镜像，需要代理；下载用 dl/clone："
            Write-Host "  下载文件: tonglu dl <URL>   克隆: tonglu clone owner/repo"
            Write-Host "  浏览主站: 开本地代理后运行 tonglu github -Mode proxy"
        }
    } else {
        $u = if ($S.mirror) { $S.mirror + $(if($Site -eq "hf"){$S.url.Substring("https://huggingface.co".Length)}else{""}) } else { $S.url }
        if (-not $Json) { Write-Host ("[{0}] 镜像模式: {1}" -f $S.desc, $u) }
        Open-Browser $u
    }
}

# ---------- 主流程 ----------
$reachable = Test-GithubReachable
$proxyPort = Find-LocalProxy
$result = @{ site=$Site; desc=$S.desc; url=$S.url; mode=$Mode; reachable=$reachable;
            proxy=$proxyPort; hostsWritten=$false; mirror=$null }

# auto 策略：直连 → 本地代理 → hosts(写完自检，失败退代理) → 镜像/说明
$effective = $Mode
if ($Mode -eq "auto") {
    if ($reachable)               { $effective = "direct" }
    elseif ($proxyPort -gt 0)     { $effective = "proxy" }
    elseif (Is-Admin)             { $effective = "hosts" }
    else                          { $effective = "mirror" }
}

switch ($effective) {
    "direct" {
        $result.mode = "direct"
        if (-not $Json) { Write-Host ("[{0}] 网络直达，直接打开 {1}" -f $S.desc, $S.url) }
        Open-Browser $S.url
    }
    "hosts" {
        $map = @{}
        foreach ($h in $S.hosts) {
            foreach ($ip in (Resolve-DnsVia $h)) {
                # 只认真 TLS（curl --resolve：SNI+证书+HTTP 全链路），不退回坏 TCP IP
                if (Test-IpHttps $ip $h 2000) { $map[$h] = $ip; break }
            }
        }
        # 主站没解析出来 == 失败（子域名是锦上添花）
        $ok = ($map.Count -gt 0) -and $map.ContainsKey($S.hosts[0])
        if (-not $ok) {
            if ($proxyPort -gt 0) {
                if (-not $Json) { Write-Host ("DoH/TLS 全部不通，改走本地代理 127.0.0.1:{0}。" -f $proxyPort) }
                $result.mode = "proxy"
                $env:HTTP_PROXY  = "http://127.0.0.1:$proxyPort"
                $env:HTTPS_PROXY = "http://127.0.0.1:$proxyPort"
                Open-Browser $S.url
            } else {
                $result.mode = "mirror"
                if (-not $Json) { Write-Host "DoH/TLS 全部不通（DNS 污染或线路被断），改用镜像/代理说明。" }
                Show-Fallback
            }
        } elseif (-not (Write-HostsBlock $map)) {
            Write-Host "写 hosts 需要管理员权限（右键『以管理员身份运行』），本次退回直接打开。"
            $result.mode = "direct"
            Open-Browser $S.url
        } else {
            $result.mode = "hosts"; $result.hostsWritten = $true
            ipconfig /flushdns | Out-Null
            if (-not $Json) {
                Write-Host ("[{0}] 已写入 hosts: {1}" -f $S.desc, ($map.GetEnumerator() | ForEach-Object {"$($_.Key)->$($_.Value)"}) -join " ")
            }
            # 写完自检用真 HTTPS（不是 TCP）；自检失败且本地有代理 → 退代理
            if (Test-GithubReachable) {
                if (-not $Json) { Write-Host "自检: github.com 已可直连。" }
                Open-Browser $S.url
            } elseif ($proxyPort -gt 0) {
                $env:HTTP_PROXY  = "http://127.0.0.1:$proxyPort"
                $env:HTTPS_PROXY = "http://127.0.0.1:$proxyPort"
                if (-not $Json) { Write-Host "hosts 自检未通过，改走本地代理 127.0.0.1:$proxyPort。" }
                Open-Browser $S.url
            } else {
                if (-not $Json) { Write-Host "警告: 写入后自检未通过，浏览器若打不开请运行 doctor。" }
                Open-Browser $S.url
            }
        }
    }
    "proxy" {
        $result.mode = "proxy"
        $env:HTTP_PROXY  = "http://127.0.0.1:$proxyPort"
        $env:HTTPS_PROXY = "http://127.0.0.1:$proxyPort"
        if (-not $Json) { Write-Host ("[{0}] 走本地代理 127.0.0.1:{1} 打开" -f $S.desc, $proxyPort) }
        Open-Browser $S.url
    }
    "mirror" {
        $result.mode = "mirror"; $result.mirror = $S.mirror
        Show-Fallback
    }
}

if ($Json) { $result | ConvertTo-Json -Depth 3 }