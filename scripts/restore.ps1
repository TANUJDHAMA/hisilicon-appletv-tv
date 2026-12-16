param(
    [Parameter(Mandatory = $true)][string]$TvHost
)

$target = "${TvHost}:5555"
Write-Host "Connecting to $target..."
adb connect $target
adb -s $target wait-for-device

$packages = @(
    "com.google.android.youtube.tv",
    "com.netflix.mediaclient",
    "com.amazon.amazonvideo.livingroom",
    "in.startv.hotstar",
    "com.hisilicon.miracast",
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

foreach ($pkg in $packages) {
    adb -s $target shell "pm enable --user 0 $pkg 2>/dev/null || true" | Out-Null
}

Write-Host "Restoring stock home activity & accessibility..."
adb -s $target shell "pm enable --user 0 com.vstv.pisces.wave.launcher"
adb -s $target shell "cmd appops reset --user 0 com.vstv.pisces.wave.launcher"
adb -s $target shell "cmd package set-home-activity com.vstv.pisces.wave.launcher/com.vstv.pisces.wave.launcher.activity.MainActivity"
adb -s $target shell "settings put secure enabled_accessibility_services 'com.hisilicon.rmservice/com.hisilicon.rmservice.HiRMService:com.vstv.app.navigation/com.vstv.app.navigation.TvNavigation'"

Write-Host "Restoring Private DNS, animations, and screensaver..."
adb -s $target shell "settings put global private_dns_mode opportunistic"
adb -s $target shell "settings delete global private_dns_specifier"
adb -s $target shell "settings put global wifi_networks_available_notification_on 1"
adb -s $target shell "settings put global assisted_gps_enabled 1"
adb -s $target shell "settings put secure location_providers_allowed gps"
adb -s $target shell "settings put global mobile_data_always_on 1"
adb -s $target shell "settings put global send_action_app_error 1"
adb -s $target shell "settings put global window_animation_scale 0.5"
adb -s $target shell "settings put global transition_animation_scale 0.5"
adb -s $target shell "settings put global animator_duration_scale 0.5"
adb -s $target shell "settings put secure screensaver_components com.google.android.deskclock/com.android.deskclock.Screensaver"
adb -s $target shell "settings put secure screensaver_default_component com.google.android.deskclock/com.android.deskclock.Screensaver"

adb -s $target root | Out-Null
Start-Sleep -Seconds 2
adb connect $target | Out-Null
adb -s $target shell "mount -o rw,remount / && rm -rf /system/app/CleanTvHome && sync && mount -o ro,remount /"
adb -s $target shell "mount -o rw,remount /vendor && [ -f /vendor/build.prop.bak ] && mv /vendor/build.prop.bak /vendor/build.prop && chmod 0600 /vendor/build.prop && chcon u:object_r:vendor_file:s0 /vendor/build.prop; [ -f /vendor/usr/keylayout/Vendor_0001_Product_0001.kl.bak ] && mv /vendor/usr/keylayout/Vendor_0001_Product_0001.kl.bak /vendor/usr/keylayout/Vendor_0001_Product_0001.kl && chmod 0644 /vendor/usr/keylayout/Vendor_0001_Product_0001.kl && chcon u:object_r:same_process_hal_file:s0 /vendor/usr/keylayout/Vendor_0001_Product_0001.kl; sync && mount -o ro,remount /vendor"
adb -s $target shell "[ -f /atv/bootvideo/bootanimation.zip.bak ] && mv /atv/bootvideo/bootanimation.zip.bak /atv/bootvideo/bootanimation.zip && chmod 0644 /atv/bootvideo/bootanimation.zip && chcon u:object_r:atv_file:s0 /atv/bootvideo/bootanimation.zip"
adb -s $target uninstall com.gathin.tvhome 2>$null

Write-Host "Stock TV restored! Rebooting..."
adb -s $target reboot
