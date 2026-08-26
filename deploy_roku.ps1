# Roku Deployment PowerShell Script
# This script builds the JellyVibe Roku app and deploys to your device.
#
# !!! WARNING: The Living Room Roku IP is 192.168.1.196. DO NOT CHANGE IT !!!

$RokuPass = "whit"
$RokuUser = "rokudev"
$ConfigFile = Join-Path $PSScriptRoot "bsconfig.deploy.json"
$Config = $null

if (Test-Path $ConfigFile) {
    try {
        $Config = Get-Content $ConfigFile -Raw | ConvertFrom-Json
        if ($Config.password) { $RokuPass = $Config.password }
        if ($Config.username) { $RokuUser = $Config.username }
        Write-Host "[INFO] Loaded deployment config from $ConfigFile" -ForegroundColor Gray
    } catch {
        Write-Host "[WARNING] Could not parse $ConfigFile. Using fallbacks." -ForegroundColor Yellow
    }
}

Write-Host ""
Write-Host "=== JellyVibe Deployment ===" -ForegroundColor Yellow

# !!! DO NOT CHANGE: Living Room Roku = 192.168.1.196 !!!
$RokuIP = "192.168.1.181"

Write-Host ""
Write-Host "[1/3] Cleaning old build artifacts..." -ForegroundColor Cyan
if (Test-Path "build") { Remove-Item -Recurse -Force "build" }
if (Test-Path "out") { Remove-Item -Recurse -Force "out" }

Write-Host ""
Write-Host "[2/3] Building package..." -ForegroundColor Cyan
$bsc = Join-Path $PSScriptRoot "node_modules\.bin\bsc.cmd"
if (-not (Test-Path $bsc)) {
    Write-Host "[ERROR] Could not find bsc at $bsc" -ForegroundColor Red
    exit 1
}
cmd.exe /c "$bsc --project $ConfigFile"
$buildExit = $LASTEXITCODE

if ($buildExit -ne 0) {
    Write-Host "[ERROR] Build failed with exit code $buildExit" -ForegroundColor Red
    exit 1
}

$zipPath = "out\JellyVibe.zip"
if (-not (Test-Path $zipPath)) {
    Write-Host "[ERROR] Build completed but zip not found at: $zipPath" -ForegroundColor Red
    exit 1
}

$zipSize = (Get-Item $zipPath).Length / 1KB
Write-Host "Build complete! Package size: $([math]::Round($zipSize, 1)) KB" -ForegroundColor Green

Write-Host ""
Write-Host "[3/3] Sideloading to Roku at $RokuIP..." -ForegroundColor Cyan

if (-not (Test-Connection -ComputerName $RokuIP -Count 1 -Quiet -ErrorAction SilentlyContinue)) {
    Write-Host "[WARNING] Roku at $RokuIP is not responding to ping. Deployment may fail." -ForegroundColor Yellow
}

$uploadUrl = "http://$RokuIP/plugin_install"
$result = & "curl.exe" -sS --user "$RokuUser`:$RokuPass" --digest -F "archive=@$zipPath" -F "mysubmit=Replace" $uploadUrl 2>&1
$uploadExit = $LASTEXITCODE

if ($uploadExit -ne 0) {
    Write-Host "[ERROR] Sideload failed with exit code $uploadExit" -ForegroundColor Red
    Write-Host $result
    exit 1
}

Write-Host ""
Write-Host "Deployment Complete! App should be launching on your Roku." -ForegroundColor Green
Write-Host "Run '.\rokudebug.ps1 $RokuIP' to open a debug console." -ForegroundColor Yellow