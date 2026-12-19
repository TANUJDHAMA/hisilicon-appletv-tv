# Optimize 512 MB Hi3751 Android 9 TVs for heavy apps (TizenTube Cobalt, etc.)
# - Raises topapp/lowram cgroup caps (from 170M -> 320M / 220M) so foreground video apps are not throttled
# - Tunes LMK minfree tiers & VM (swappiness=100, vfs_cache_pressure=150, zramsize=75% lz4)
# - Restricts persistent background RAM hoarders while keeping foreground launch working
# - Points YouTube remote button (vs.cus.app3) directly to TizenTube Cobalt
param(
    [string]$Device = "",
    [string]$BackupDir = (Join-Path $PSScriptRoot "ram-backup")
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

New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null
$rcBak = Join-Path $BackupDir "init.bigfish.rc.orig"
$fsBak = Join-Path $BackupDir "fstab.swap.bigfish.orig"
$bpBak = Join-Path $BackupDir "build.prop.orig"

if (!(Test-Path $rcBak)) { Invoke-Adb @("pull", "/init.bigfish.rc", $rcBak) }
if (!(Test-Path $fsBak)) { Invoke-Adb @("pull", "/vendor/etc/fstab.swap.bigfish", $fsBak) }
if (!(Test-Path $bpBak)) { Invoke-Adb @("pull", "/vendor/build.prop", $bpBak) }

$rc = [System.IO.File]::ReadAllText($rcBak)
$rc = $rc.Replace('write /sys/fs/cgroup/memory/lowram/memory.limit_in_bytes "160M"', 'write /sys/fs/cgroup/memory/lowram/memory.limit_in_bytes "220M"')
$rc = $rc.Replace('write /sys/fs/cgroup/memory/lowram/memory.soft_limit_in_bytes "128M"', 'write /sys/fs/cgroup/memory/lowram/memory.soft_limit_in_bytes "160M"')
$rc = $rc.Replace('write /sys/fs/cgroup/memory/topapp/memory.limit_in_bytes "170M"', 'write /sys/fs/cgroup/memory/topapp/memory.limit_in_bytes "320M"')
$rc = $rc.Replace('write /sys/fs/cgroup/memory/topapp/memory.soft_limit_in_bytes "128M"', 'write /sys/fs/cgroup/memory/topapp/memory.soft_limit_in_bytes "240M"')
$rc = $rc.Replace('write /sys/fs/cgroup/memory/topapp/memory.swappiness "80"', 'write /sys/fs/cgroup/memory/topapp/memory.swappiness "100"')
$rc = $rc.Replace('write /sys/module/lowmemorykiller/parameters/minfree "1608,18432,21504,24576,27648,30720"', 'write /sys/module/lowmemorykiller/parameters/minfree "1608,6144,9216,12288,16384,20480"')
$rc = $rc.Replace('    write /proc/sys/vm/min_free_kbytes "5120"', "    write /proc/sys/vm/min_free_kbytes `"4096`"`n    write /proc/sys/vm/extra_free_kbytes `"4096`"`n    write /proc/sys/vm/swappiness `"100`"`n    write /proc/sys/vm/vfs_cache_pressure `"150`"")
$rc = $rc -replace "`r`n", "`n"
$rcOut = Join-Path $BackupDir "init.bigfish.rc.tuned"
[System.IO.File]::WriteAllText($rcOut, $rc, (New-Object System.Text.UTF8Encoding $false))

$fs = [System.IO.File]::ReadAllText($fsBak).Replace("zramsize=63%", "zramsize=75%") -replace "`r`n", "`n"
$fsOut = Join-Path $BackupDir "fstab.swap.bigfish.tuned"
[System.IO.File]::WriteAllText($fsOut, $fs, (New-Object System.Text.UTF8Encoding $false))

$bp = [System.IO.File]::ReadAllText($bpBak).Replace("vs.cus.app3=com.google.android.youtube.tv", "vs.cus.app3=io.gh.reisxd.tizentube.cobalt") -replace "`r`n", "`n"
$bpOut = Join-Path $BackupDir "build.prop.tuned"
[System.IO.File]::WriteAllText($bpOut, $bp, (New-Object System.Text.UTF8Encoding $false))

Invoke-Adb @("push", $rcOut, "/data/local/tmp/tuned_init.bigfish.rc")
Invoke-Adb @("push", $fsOut, "/data/local/tmp/tuned_fstab.swap.bigfish")
Invoke-Adb @("push", $bpOut, "/data/local/tmp/tuned_vendor_build.prop")

Invoke-Adb @("shell", "mount -o rw,remount / && mount -o rw,remount /vendor && cp /data/local/tmp/tuned_init.bigfish.rc /init.bigfish.rc && chmod 0750 /init.bigfish.rc && chown root:shell /init.bigfish.rc && chcon u:object_r:rootfs:s0 /init.bigfish.rc && cp /data/local/tmp/tuned_fstab.swap.bigfish /vendor/etc/fstab.swap.bigfish && chmod 0644 /vendor/etc/fstab.swap.bigfish && chcon u:object_r:vendor_configs_file:s0 /vendor/etc/fstab.swap.bigfish && cp /data/local/tmp/tuned_vendor_build.prop /vendor/build.prop && chmod 0644 /vendor/build.prop && chcon u:object_r:vendor_file:s0 /vendor/build.prop && rm -f /data/local/tmp/tuned_* && sync")

Invoke-Adb @("shell", 'for p in tv.cloudwalker.channels com.android.vending com.vstv.appstore com.vstv.factorytest com.hisilicon.android.music; do cmd appops set $p RUN_IN_BACKGROUND ignore; cmd appops set $p RUN_ANY_IN_BACKGROUND ignore; am set-standby-bucket $p restricted 2>/dev/null; am force-stop $p; done')

Write-Host "512 MB RAM tuning applied cleanly. Reboot TV to activate updated init/zram settings."
