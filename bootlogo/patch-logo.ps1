# Flash a custom 1920x1080 baseline JPEG splash logo to the Hi3751 /dev/block/by-name/logo partition (HI_DB format)
param(
    [string]$Device = "",
    [string]$JpgPath = (Join-Path $PSScriptRoot "google-tv-splash.jpg"),
    [string]$BackupDir = (Join-Path $PSScriptRoot "backup"),
    [switch]$Restore
)

$ErrorActionPreference = "Stop"
$adbArgs = @()
if ($Device) { $adbArgs = @("-s", $Device) }

function Invoke-Adb([string[]]$cmdArgs) {
    $all = $adbArgs + $cmdArgs
    & adb @all
    if ($LASTEXITCODE -ne 0) { throw "adb $($cmdArgs -join ' ') failed with exit code $LASTEXITCODE" }
}

Invoke-Adb @("root")
Start-Sleep -Seconds 2
if ($Device) { & adb connect $Device | Out-Null }
Invoke-Adb @("wait-for-device")

$logoBlock = (& adb @adbArgs shell "readlink -f /dev/block/by-name/logo 2>/dev/null || echo /dev/block/mmcblk0p9").Trim()
Write-Host "Target logo partition: $logoBlock"

New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null
$stockBackup = Join-Path $BackupDir "stock-logo-512k.bin"

if ($Restore) {
    if (!(Test-Path $stockBackup)) { throw "No stock backup found at $stockBackup" }
    Invoke-Adb @("push", $stockBackup, "/data/local/tmp/restore_logo.bin")
    Invoke-Adb @("shell", "dd if=/data/local/tmp/restore_logo.bin of=$logoBlock bs=65536 && sync && rm -f /data/local/tmp/restore_logo.bin")
    Write-Host "Stock logo restored from $stockBackup"
    exit 0
}

if (!(Test-Path $JpgPath)) { throw "JPEG not found: $JpgPath" }
$jpg = [System.IO.File]::ReadAllBytes($JpgPath)
if ($jpg.Length -gt 450000) { throw "JPEG is $($jpg.Length) bytes; keep under 450 KB so it stays safely inside the 512 KB window." }
if ($jpg[0] -ne 0xFF -or $jpg[1] -ne 0xD8) { throw "Input file is not a valid JPEG." }

$sof = 0
for ($i = 0; $i -lt $jpg.Length - 1; $i++) {
    if ($jpg[$i] -eq 0xFF -and ($jpg[$i + 1] -eq 0xC0 -or $jpg[$i + 1] -eq 0xC2)) { $sof = $jpg[$i + 1]; break }
}
if ($sof -ne 0xC0) { throw "Bootloader requires Baseline JPEG (SOF0 0xC0); input uses 0x$($sof.ToString('X2'))." }

if (!(Test-Path $stockBackup)) {
    Write-Host "Backing up stock 512 KB logo partition header to $stockBackup ..."
    Invoke-Adb @("shell", "dd if=$logoBlock bs=65536 count=8 of=/data/local/tmp/stock_logo_512k.bin 2>/dev/null")
    Invoke-Adb @("pull", "/data/local/tmp/stock_logo_512k.bin", $stockBackup)
    Invoke-Adb @("shell", "rm -f /data/local/tmp/stock_logo_512k.bin")
}

$stock = [System.IO.File]::ReadAllBytes($stockBackup)
if ($stock[0] -ne 0x23 -or $stock[1] -ne 0x23 -or $stock[2] -ne 0x23 -or $stock[3] -ne 0x00) {
    throw "Unexpected HI_DB magic header in $logoBlock (expected ###\\0). Aborting safely."
}

$out = New-Object byte[] 524288
[Array]::Copy($stock, 0, $out, 0, 8192)
$lenBytes = [BitConverter]::GetBytes([uint32]$jpg.Length)
[Array]::Copy($lenBytes, 0, $out, 0x78, 4)
[Array]::Copy($jpg, 0, $out, 8192, $jpg.Length)

$stagedBin = Join-Path $BackupDir "patched-logo-512k.bin"
[System.IO.File]::WriteAllBytes($stagedBin, $out)
$expectedHash = (Get-FileHash $stagedBin -Algorithm SHA256).Hash.ToLower()

Invoke-Adb @("push", $stagedBin, "/data/local/tmp/new_logo_512k.bin")
$deviceOut = (& adb @adbArgs shell "dd if=/data/local/tmp/new_logo_512k.bin of=$logoBlock bs=65536 && sync && rm -f /data/local/tmp/new_logo_512k.bin && dd if=$logoBlock bs=65536 count=8 2>/dev/null | sha256sum")
$deviceHash = ($deviceOut -split '\s+')[0].Trim().ToLower()
if ($deviceHash -ne $expectedHash) {
    throw "SHA256 verification mismatch! expected=$expectedHash device=$deviceHash"
}

Write-Host "Successfully flashed $JpgPath ($($jpg.Length) bytes, sha256=$deviceHash) to $logoBlock. Reboot to view."
