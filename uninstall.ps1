[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$MpvConfigDir = (Join-Path $env:APPDATA "mpv"),
    [string]$InstallRoot = (Join-Path $env:LOCALAPPDATA "mpv-danmaku-toolkit"),
    [switch]$KeepRuntime
)

$pluginPath = Join-Path $MpvConfigDir "scripts\uosc_danmaku"
$optionPath = Join-Path $MpvConfigDir "script-opts\uosc_danmaku.conf"
$autostartPath = Join-Path ([Environment]::GetFolderPath("Startup")) "MPV-Danmaku-Toolkit.vbs"

$nodeExe = Get-ChildItem -LiteralPath $InstallRoot -Filter "danmu-api-node.exe" -Recurse -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -match "node-v.*-win-x64" } |
    Select-Object -First 1 -ExpandProperty FullName
if ($nodeExe) {
    Get-Process danmu-api-node -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -eq $nodeExe } |
        Stop-Process -Force
}

foreach ($path in @($pluginPath, $optionPath, $autostartPath)) {
    if ((Test-Path -LiteralPath $path) -and $PSCmdlet.ShouldProcess($path, "Remove")) {
        Remove-Item -LiteralPath $path -Recurse -Force
    }
}

if (-not $KeepRuntime -and (Test-Path -LiteralPath $InstallRoot) -and
    $PSCmdlet.ShouldProcess($InstallRoot, "Remove runtime")) {
    Remove-Item -LiteralPath $InstallRoot -Recurse -Force
}

Write-Host "MPV Danmaku Toolkit uninstalled."
