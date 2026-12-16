param(
    [Parameter(Mandatory = $true)][string]$TvHost,
    [string]$App1Package = "app.fluffy",                       # JioHotstar button (key 485 -> VS_APP1)
    [string]$App4Package = "com.phlox.tvwebbrowser",           # Prime Video button (key 488 -> VS_APP4)
    [string]$App12Package = "org.localsend.localsend_app",     # MX Player button (key 387 -> VS_APP12)
    [string]$App13Package = "com.android.vending",             # SonyLIV button (key 600 -> VS_APP13)
    [switch]$NoReboot
)

$ErrorActionPreference = "Stop"
$target = if ($TvHost -match ":") { $TvHost } else { "${TvHost}:5555" }
adb connect $target | Out-Null
adb -s $target root | Out-Null
Start-Sleep -Seconds 2
adb connect $target | Out-Null

Write-Host "Remapping /vendor/build.prop hotkeys ($App1Package, $App4Package, $App12Package, $App13Package)..."
adb -s $target shell "mount -o rw,remount /vendor"
adb -s $target shell "[ -f /vendor/build.prop.bak ] || cp /vendor/build.prop /vendor/build.prop.bak"
adb -s $target shell "[ -f /vendor/usr/keylayout/Vendor_0001_Product_0001.kl.bak ] || cp /vendor/usr/keylayout/Vendor_0001_Product_0001.kl /vendor/usr/keylayout/Vendor_0001_Product_0001.kl.bak"

adb -s $target shell "sed -i 's/^vs.cus.app1=.*/vs.cus.app1=$App1Package/; s/^vs.cus.app4=.*/vs.cus.app4=$App4Package/; s/^vs.cus.app12=.*/vs.cus.app12=$App12Package/; s/^vs.cus.app13=.*/vs.cus.app13=$App13Package/' /vendor/build.prop"
adb -s $target shell "sed -i 's/\(key 387[[:space:]]*\)VS_MOUSE/\1VS_APP12/' /vendor/usr/keylayout/Vendor_0001_Product_0001.kl"
adb -s $target shell "chmod 0600 /vendor/build.prop && chcon u:object_r:vendor_file:s0 /vendor/build.prop"
adb -s $target shell "chmod 0644 /vendor/usr/keylayout/Vendor_0001_Product_0001.kl && chcon u:object_r:same_process_hal_file:s0 /vendor/usr/keylayout/Vendor_0001_Product_0001.kl"
adb -s $target shell "sync && mount -o ro,remount /vendor"

if (-not $NoReboot) {
    Write-Host "Rebooting TV so init reloads vs.cus.app* properties..."
    adb -s $target reboot
}
