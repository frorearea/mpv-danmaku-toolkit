[CmdletBinding()]
param(
    [string]$MpvConfigDir = "",
    [string]$InstallRoot = (Join-Path $env:LOCALAPPDATA "mpv-danmaku-toolkit"),
    [switch]$NoAutostart
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$danmuApiCommit = "84d22da9a9ddd2eaa365b6118e7fabbc31198d70"
$nodeVersion = "24.18.0"
$nodeFolderName = "node-v$nodeVersion-win-x64"
$nodeArchiveUrl = "https://npmmirror.com/mirrors/node/v$nodeVersion/$nodeFolderName.zip"
$danmuApiArchiveUrl = "https://github.com/huangxd-/danmu_api/archive/$danmuApiCommit.zip"
$npmRegistry = "https://registry.npmmirror.com"
$port = 9321

function Resolve-MpvConfigDirectory {
    param([string]$RequestedPath)

    if ($RequestedPath) {
        return [System.IO.Path]::GetFullPath($RequestedPath)
    }

    $portableCandidate = Join-Path (Get-Location) "portable_config"
    if (Test-Path -LiteralPath $portableCandidate) {
        return $portableCandidate
    }

    return Join-Path $env:APPDATA "mpv"
}

function Expand-ZipCleanly {
    param(
        [string]$Archive,
        [string]$Destination
    )

    if (Test-Path -LiteralPath $Destination) {
        Remove-Item -LiteralPath $Destination -Recurse -Force
    }
    New-Item -ItemType Directory -Path $Destination -Force | Out-Null
    Expand-Archive -LiteralPath $Archive -DestinationPath $Destination -Force
}

$repoRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$mpvConfig = Resolve-MpvConfigDirectory $MpvConfigDir
$downloadRoot = Join-Path $InstallRoot "downloads"
$serverRoot = Join-Path $InstallRoot "server"
$nodeRoot = Join-Path $InstallRoot $nodeFolderName
$logRoot = Join-Path $InstallRoot "logs"

New-Item -ItemType Directory -Path $mpvConfig -Force | Out-Null
New-Item -ItemType Directory -Path $downloadRoot -Force | Out-Null
New-Item -ItemType Directory -Path $logRoot -Force | Out-Null

$nodeArchive = Join-Path $downloadRoot "$nodeFolderName.zip"
if (-not (Test-Path -LiteralPath (Join-Path $nodeRoot "node.exe"))) {
    Write-Host "Downloading portable Node.js from npmmirror..."
    Invoke-WebRequest -Uri $nodeArchiveUrl -OutFile $nodeArchive
    Expand-ZipCleanly -Archive $nodeArchive -Destination $InstallRoot
}

$serverArchive = Join-Path $downloadRoot "danmu-api-$danmuApiCommit.zip"
if (-not (Test-Path -LiteralPath (Join-Path $serverRoot "package.json"))) {
    Write-Host "Downloading danmu_api..."
    Invoke-WebRequest -Uri $danmuApiArchiveUrl -OutFile $serverArchive
    $serverExtractRoot = Join-Path $downloadRoot "danmu-api-extracted"
    Expand-ZipCleanly -Archive $serverArchive -Destination $serverExtractRoot
    $extractedServer = Get-ChildItem -LiteralPath $serverExtractRoot -Directory | Select-Object -First 1
    if (-not $extractedServer) {
        throw "The danmu_api archive did not contain a source directory."
    }
    Move-Item -LiteralPath $extractedServer.FullName -Destination $serverRoot
}

# Bind both local services to loopback only.
$serverEntry = Join-Path $serverRoot "danmu_api\server.js"
$serverCode = Get-Content -LiteralPath $serverEntry -Raw
$serverCode = $serverCode.Replace(
    "mainServer.listen(mainPort, () => {",
    "mainServer.listen(mainPort, '127.0.0.1', () => {"
)
$serverCode = $serverCode.Replace(
    "proxyServer.listen(5321, () => {",
    "proxyServer.listen(5321, '127.0.0.1', () => {"
)
Set-Content -LiteralPath $serverEntry -Value $serverCode -Encoding utf8

$nodeExe = Join-Path $nodeRoot "node.exe"
$npmCli = Join-Path $nodeRoot "node_modules\npm\bin\npm-cli.js"
Write-Host "Installing API dependencies from npmmirror..."
& $nodeExe $npmCli install --prefix $serverRoot --registry $npmRegistry
if ($LASTEXITCODE -ne 0) {
    throw "npm install failed with exit code $LASTEXITCODE."
}

# Give this runtime a dedicated process name so broad `taskkill /IM node.exe`
# commands from unrelated services do not terminate the danmaku API.
$dedicatedNodeExe = Join-Path $nodeRoot "danmu-api-node.exe"
if (-not (Test-Path -LiteralPath $dedicatedNodeExe)) {
    Move-Item -LiteralPath $nodeExe -Destination $dedicatedNodeExe
}

$token = [guid]::NewGuid().ToString("N")
$configRoot = Join-Path $serverRoot "config"
New-Item -ItemType Directory -Path $configRoot -Force | Out-Null
$apiConfig = @"
TOKEN=$token
DANMU_API_PORT=$port
SOURCE_ORDER=douban,bilibili,tencent,iqiyi,youku,animeko,dandan
PLATFORM_ORDER=bilibili1,qq,qiyi,youku,animeko,dandan
VOD_RETURN_MODE=fastest
VOD_REQUEST_TIMEOUT=10000
OTHER_SERVER=https://api.danmu.icu
"@
Set-Content -LiteralPath (Join-Path $configRoot ".env") -Value $apiConfig -Encoding utf8

$scriptsRoot = Join-Path $mpvConfig "scripts"
$scriptOptsRoot = Join-Path $mpvConfig "script-opts"
New-Item -ItemType Directory -Path $scriptsRoot -Force | Out-Null
New-Item -ItemType Directory -Path $scriptOptsRoot -Force | Out-Null

$pluginDestination = Join-Path $scriptsRoot "uosc_danmaku"
if (Test-Path -LiteralPath $pluginDestination) {
    $backupName = "uosc_danmaku.backup-" + (Get-Date -Format "yyyyMMdd-HHmmss")
    Move-Item -LiteralPath $pluginDestination -Destination (Join-Path $scriptsRoot $backupName)
}
Copy-Item -LiteralPath (Join-Path $repoRoot "plugin\uosc_danmaku") -Destination $pluginDestination -Recurse

$mpvOptionPath = Join-Path $scriptOptsRoot "uosc_danmaku.conf"
if (Test-Path -LiteralPath $mpvOptionPath) {
    Copy-Item -LiteralPath $mpvOptionPath -Destination "$mpvOptionPath.backup-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
}
$mpvOptions = Get-Content -LiteralPath (Join-Path $repoRoot "config\uosc_danmaku.conf.template") -Raw
$mpvOptions = $mpvOptions.Replace("__API_SERVER__", "http://127.0.0.1:$port/$token")
Set-Content -LiteralPath $mpvOptionPath -Value $mpvOptions -Encoding utf8

$startScript = @'
$ErrorActionPreference = "Stop"
$runtimeRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$serverRoot = Join-Path $runtimeRoot "server"
$nodePath = Get-ChildItem -LiteralPath $runtimeRoot -Filter "danmu-api-node.exe" -Recurse |
    Where-Object { $_.FullName -match "node-v.*-win-x64" } |
    Select-Object -First 1 -ExpandProperty FullName
$serverEntry = Join-Path $serverRoot "danmu_api\server.js"
$logRoot = Join-Path $runtimeRoot "logs"

$client = [System.Net.Sockets.TcpClient]::new()
try {
    $client.Connect("127.0.0.1", 9321)
    exit 0
} catch {
} finally {
    $client.Dispose()
}

New-Item -ItemType Directory -Path $logRoot -Force | Out-Null
Start-Process -FilePath $nodePath `
    -ArgumentList "`"$serverEntry`"" `
    -WorkingDirectory $serverRoot `
    -WindowStyle Hidden `
    -RedirectStandardOutput (Join-Path $logRoot "server.log") `
    -RedirectStandardError (Join-Path $logRoot "server-error.log")
'@
$startScriptPath = Join-Path $InstallRoot "start-danmu-api.ps1"
Set-Content -LiteralPath $startScriptPath -Value $startScript -Encoding utf8

$watchScript = @'
$ErrorActionPreference = "Stop"
$createdNew = $false
$mutex = [System.Threading.Mutex]::new(
    $true,
    "Local\MPVDanmakuToolkitWatchdog",
    [ref]$createdNew
)
if (-not $createdNew) {
    $mutex.Dispose()
    exit 0
}

$startScript = Join-Path $PSScriptRoot "start-danmu-api.ps1"
try {
    while ($true) {
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $startScript
        Start-Sleep -Seconds 15
    }
} finally {
    $mutex.ReleaseMutex()
    $mutex.Dispose()
}
'@
$watchScriptPath = Join-Path $InstallRoot "watch-danmu-api.ps1"
Set-Content -LiteralPath $watchScriptPath -Value $watchScript -Encoding utf8

if (-not $NoAutostart) {
    $startupRoot = [Environment]::GetFolderPath("Startup")
    $autostartPath = Join-Path $startupRoot "MPV-Danmaku-Toolkit.vbs"
    $escapedWatchPath = $watchScriptPath.Replace('"', '""')
    $vbs = "CreateObject(`"WScript.Shell`").Run `"powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"`"$escapedWatchPath`"`"`", 0, False"
    Set-Content -LiteralPath $autostartPath -Value $vbs -Encoding ascii
}

Start-Process powershell.exe `
    -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$watchScriptPath`"" `
    -WindowStyle Hidden
Write-Host ""
Write-Host "MPV Danmaku Toolkit installed successfully."
Write-Host "MPV config: $mpvConfig"
Write-Host "API runtime: $InstallRoot"
Write-Host "API endpoint: http://127.0.0.1:$port/$token"
