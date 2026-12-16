param(
    [Parameter(Mandatory = $true)][string]$TvHost,
    [switch]$SkipDebloat,
    [switch]$SkipBootAnim
)

$ErrorActionPreference = "Stop"
$target = "${TvHost}:5555"
$root = Split-Path -Parent $PSScriptRoot

Write-Host "Connecting to $target..."
adb connect $target
adb -s $target wait-for-device

Write-Host "Restarting adbd as root (requires userdebug / eng firmware)..."
adb -s $target root
Start-Sleep -Seconds 2
adb connect $target | Out-Null

if (-not $SkipDebloat) {
    Write-Host "Disabling stock launcher and unused bloat packages..."
    $disableList = @(
        "com.vstv.pisces.wave.launcher",
        "com.netflix.mediaclient",
        "com.amazon.amazonvideo.livingroom",
        "in.startv.hotstar",
        "com.vstv.tv.assistant",
        "com.google.android.katniss",
        "com.vstv.appstore",
        "com.vstv.diagnosis",
        "com.vstv.hotel",
        "com.vstv.tvwizard",
        "com.vstv.hi.ota",
        "com.vstv.upgradecenter",
        "com.vstv.factory",
        "com.hisilicon.tv.vsfactorytest",
        "org.vs.indic.input.method",
        "com.android.browser",
        "com.android.bips",
        "com.android.bluetoothmidiservice",
        "com.android.simappdialog",
        "com.android.pacprocessor",
        "com.android.proxyhandler",
        "com.android.wallpaperbackup",
        "com.android.backupconfirm",
        "com.android.sharedstoragebackup",
        "com.android.onetimeinitializer",
        "com.android.providers.contacts",
        "com.android.providers.blockednumber",
        "com.android.cts.ctsshim",
        "com.android.cts.priv.ctsshim"
    )
    foreach ($pkg in $disableList) {
        adb -s $target shell "pm disable-user --user 0 $pkg 2>/dev/null || true" | Out-Null
    }
}

Write-Host "Applying animation & low-RAM background tunings..."
adb -s $target shell "settings put global window_animation_scale 0.4"
adb -s $target shell "settings put global transition_animation_scale 0.4"
adb -s $target shell "settings put global animator_duration_scale 0.5"
adb -s $target shell "settings put global assisted_gps_enabled 0"
adb -s $target shell "settings put secure location_providers_allowed ''"
adb -s $target shell "settings put global mobile_data_always_on 0"
adb -s $target shell "settings put global wifi_networks_available_notification_on 0"
adb -s $target shell "settings put global send_action_app_error 0"
adb -s $target shell "settings put global private_dns_mode opportunistic"
adb -s $target shell "settings put global private_dns_specifier dns.adguard-dns.com"

Write-Host "Installing CleanTvHome as a Direct-Boot-aware system app (/system/app/CleanTvHome)..."
$apk = Join-Path $root "prebuilt\CleanTvHome-release.apk"
adb -s $target shell "mount -o rw,remount /"
adb -s $target shell "mkdir -p /system/app/CleanTvHome && chmod 0755 /system/app/CleanTvHome && chcon u:object_r:system_file:s0 /system/app/CleanTvHome"
adb -s $target push $apk /system/app/CleanTvHome/CleanTvHome.apk
adb -s $target shell "chmod 0644 /system/app/CleanTvHome/CleanTvHome.apk && chcon u:object_r:system_file:s0 /system/app/CleanTvHome/CleanTvHome.apk && sync"

Write-Host "Pushing Aerial theme overlay and wallpapers..."
$themeDir = "/sdcard/Android/data/com.gathin.tvhome/files"
adb -s $target shell "mkdir -p $themeDir/wallpapers"
adb -s $target push (Join-Path $root "theme\config.json") "$themeDir/config.json"
Get-ChildItem (Join-Path $root "theme\wallpapers") -File | ForEach-Object {
    adb -s $target push $_.FullName "$themeDir/wallpapers/$($_.Name)"
}
adb -s $target shell "printf '%s' 'aerial-custom-1' > $themeDir/theme_revision"

if (-not $SkipBootAnim) {
    Write-Host "Installing custom Apple TV boot animation (/atv/bootvideo/bootanimation.zip)..."
    adb -s $target shell "cp /atv/bootvideo/bootanimation.zip /atv/bootvideo/bootanimation.zip.bak 2>/dev/null || true"
    adb -s $target push (Join-Path $root "bootanimation\bootanimation.zip") /atv/bootvideo/bootanimation.zip
    adb -s $target shell "chmod 0644 /atv/bootvideo/bootanimation.zip && chcon u:object_r:atv_file:s0 /atv/bootvideo/bootanimation.zip"
}

adb -s $target shell "sync"
Write-Host "Rebooting TV to register CleanTvHome system package and boot animation..."
adb -s $target reboot
Start-Sleep -Seconds 28
for ($i = 0; $i -lt 20; $i++) {
    $out = adb connect $target 2>&1
    if ($out -match "connected to") { break }
    Start-Sleep -Seconds 2
}
adb -s $target wait-for-device
for ($j = 0; $j -lt 15; $j++) {
    $b = (adb -s $target shell "getprop sys.boot_completed" 2>&1).Trim()
    if ($b -eq "1") { break }
    Start-Sleep -Seconds 2
}
Start-Sleep -Seconds 4
adb -s $target shell "cmd package set-home-activity com.gathin.tvhome/.MainActivity"
adb -s $target shell "pm grant com.gathin.tvhome android.permission.ACCESS_FINE_LOCATION 2>/dev/null || true"
adb -s $target shell "pm grant com.gathin.tvhome android.permission.READ_EXTERNAL_STORAGE 2>/dev/null || true"
adb -s $target shell "cmd package compile -m speed -f com.gathin.tvhome"
adb -s $target shell "settings put secure screensaver_components com.gathin.tvhome/.ClockDream"
adb -s $target shell "settings put secure screensaver_default_component com.gathin.tvhome/.ClockDream"
adb -s $target shell "input keyevent 3"
Write-Host "Setup complete!"
