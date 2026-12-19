# ============================================================
#  TongLu 通途 v1.2  ——  国内直达 GitHub 等海外站点（dl/clone 自动测速选线）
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
if ($Site -match '^(?:dl\s+)?(https?://\S+)$') { $dlUrl = $Matches[1] }
elseif ($Site -match '^clone\s+(?:https://github\.com/)?(\S+)$') { $cloneRepo = $Matches[1] }
if ($dlUrl) {
    $orig = $dlUrl
    $fast = Find-FastestRoute
    if (-not $fast) { $fast = @{ name = "direct"; prefix = "" } }
    $u = if ($orig -match '^https://(gh-proxy\.com|ghfast\.top|gh-proxy\.net)/') { $orig } else { "$($fast.prefix)$orig" }
    $out = Join-Path (Get-Location) ([regex]::Matches($orig, '/([^/]+)$') | ForEach-Object { $_.Groups[1].Value })
    if (-not $out) { $out = Join-Path (Get-Location) "download.bin" }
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
    if ($LASTEXITCODE -ne 0) { git clone "https://github.com/$cloneRepo" }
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
                  "raw.githubusercontent.com","api.github.com","github.githubassets.com")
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
        desc = "Google"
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

# TLS(SNI) 级验证：443 握手 + 证书 + HTTP 响应，比纯 TCP 握手更接近真实可用
function Test-IpHttps($ip, $hostName, $timeoutMs = 2500) {
    # IP 直连时证书域名必然不匹配，探测期临时放行，用完恢复全局回调
    $oldCb = [System.Net.ServicePointManager]::ServerCertificateValidationCallback
    try {
        [System.Net.ServicePointManager]::ServerCertificateValidationCallback = { $true }
        [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.SecurityProtocolType]::Tls12
        $req = [System.Net.HttpWebRequest]::Create("https://${ip}/")
        $req.Host = $hostName
        $req.Method = "HEAD"; $req.Timeout = $timeoutMs; $req.ReadWriteTimeout = $timeoutMs
        $resp = $req.GetResponse(); $resp.Close(); return $true
    } catch { return $false }
    finally { [System.Net.ServicePointManager]::ServerCertificateValidationCallback = $oldCb }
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

function Test-GithubReachable { return (Test-Port "github.com") -or (Test-Port "api.github.com") }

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
        if (Test-Path $HostsPath) { $old = Get-Content $HostsPath -Raw }
        $old = ($old -split "`n" | Where-Object { $_ -notmatch [regex]::Escape($Tag) }) -join "`n"
        Set-Content -Path $HostsPath -Value ($old + ($lines -join "`n") + "`n") -Encoding ASCII
        return $true
    } catch { return $false }
}

function Remove-HostsBlock {
    if (-not (Test-Path $HostsPath)) { return }
    try {
        $lines = Get-Content $HostsPath | Where-Object { $_ -notmatch [regex]::Escape($Tag) }
        Set-Content -Path $HostsPath -Value ($lines -join "`n") -Encoding ASCII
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
        github  = Test-Port "github.com"
        api     = Test-Port "api.github.com"
        raw     = Test-Port "raw.githubusercontent.com"
        hf      = (Test-Port "huggingface.co")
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
    foreach ($h in @("github.com","codeload.github.com","raw.githubusercontent.com","api.github.com",
                     "objects.githubusercontent.com","github.githubassets.com","huggingface.co")) {
        $ips = Resolve-DnsVia $h
        if ($ips.Count -gt 0) {
            $tcpOk = @()
            foreach ($ip in $ips) {
                if (Test-Port $ip 443 1500) {
                    $tcpOk += $ip
                    if (Test-IpHttps $ip $h 2000) { $map[$h] = $ip; break }
                }
            }
            if (-not $map.ContainsKey($h) -and $tcpOk.Count -gt 0) { $map[$h] = $tcpOk[0] }
        }
    }
    if ($map.Count -eq 0) {
        Add-Content $TlLog ("{0} refresh: DoH 全部失败" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss")); return
    }
    Write-HostsBlock $map | Out-Null
    ipconfig /flushdns | Out-Null
    Add-Content $TlLog ("{0} refresh: {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"),
        (($map.Keys | ForEach-Object { "$_->$($map[$_])" }) -join " "))
}
if ($Mode -eq "serve-loop") { while ($true) { Invoke-TlRefresh; Start-Sleep -Seconds 600 }; exit 0 }
if ($Mode -eq "serve") {
    $run = Get-TlPid
    if ($run) { Write-Host "通途已在后台运行（pid $run）。"; exit 0 }
    New-Item -ItemType Directory -Path $TlDir -Force | Out-Null
    $proc = Start-Process powershell -WindowStyle Hidden -PassThru -ArgumentList @(
        "-NoProfile","-ExecutionPolicy","Bypass","-File",('"{0}"' -f $PSCommandPath),"-Mode","serve-loop")
    Set-Content -Path $TlPidFile -Value $proc.Id
    Write-Host ("通途已启动后台（pid {0}），每 10 分钟刷新一次 hosts。日志: {1}" -f $proc.Id, $TlLog)
    if (-not (Is-Admin)) { Write-Host "提示: 当前非管理员，写 hosts 可能失败；下载/克隆仍可用 gh-proxy 前缀加速，不影响使用。" }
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
    if ($run) { Stop-Process -Id $run -ErrorAction SilentlyContinue; Remove-Item $TlPidFile -ErrorAction SilentlyContinue; Write-Host "已停止后台通途。" }
    else { Remove-Item $TlPidFile -ErrorAction SilentlyContinue; Write-Host "通途未在运行。" }
    exit 0
}

# ---------- 主流程 ----------
$reachable = Test-GithubReachable
$proxyPort = Find-LocalProxy
$result = @{ site=$Site; desc=$S.desc; url=$S.url; mode=$Mode; reachable=$reachable;
            proxy=$proxyPort; hostsWritten=$false; mirror=$null }

# auto 策略：通 → 直接开浏览器；不通且是管理员 → 写 hosts；否则找代理；再不行 → 镜像
$effective = $Mode
if ($Mode -eq "auto") {
    if ($reachable)               { $effective = "direct" }
    elseif (Is-Admin)             { $effective = "hosts" }
    elseif ($proxyPort -gt 0)     { $effective = "proxy" }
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
            $ips = Resolve-DnsVia $h
            if ($ips.Count -gt 0) {
                # 先 TCP 握手，再 TLS(SNI) 验证，选真实可用的第一个；全 TLS 不通则退回 TCP 通的
                $tcpOk = @()
                foreach ($ip in $ips) {
                    if (Test-Port $ip 443 1500) {
                        $tcpOk += $ip
                        if (Test-IpHttps $ip $h 2000) { $map[$h] = $ip; break }
                    }
                }
                if (-not $map.ContainsKey($h) -and $tcpOk.Count -gt 0) { $map[$h] = $tcpOk[0] }
            }
        }
        if ($map.Count -eq 0) {
            $result.mode = "mirror"
            if (-not $Json) { Write-Host "DoH 解析失败，改用镜像。" }
            Open-Browser ($S.mirror + $S.url)
        } elseif (-not (Write-HostsBlock $map)) {
            Write-Host "写 hosts 需要管理员权限（右键『以管理员身份运行』），本次退回直接打开。"
            $result.mode = "direct"
            Open-Browser $S.url
        } else {
            $result.mode = "hosts"; $result.hostsWritten = $true
            ipconfig /flushdns | Out-Null
            if (-not $Json) {
                Write-Host ("[{0}] 已写入 hosts: {1}" -f $S.desc, ($map.GetEnumerator() | ForEach-Object {"$($_.Key)->$($_.Value)"}) -join " ")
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
        $u = if ($S.mirror.StartsWith("http")) { $S.mirror + $(if($Site -eq "hf"){$S.url.Substring("https://huggingface.co".Length)}else{""}) } else { $S.url }
        if ($Site -eq "github") { $u = $S.mirror + $S.url }
        if (-not $Json) { Write-Host ("[{0}] 镜像模式: {1}" -f $S.desc, $u) }
        Open-Browser $u
    }
}

if ($Json) { $result | ConvertTo-Json -Depth 3 }