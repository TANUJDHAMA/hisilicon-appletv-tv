param(
    [string]$TvHost = "",
    [string]$DownloadDir = (Join-Path (Split-Path -Parent $PSScriptRoot) "tv_apps"),
    [switch]$Install
)

$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Force -Path $DownloadDir | Out-Null

# Pinned verified armeabi-v7a open-source TV releases used on Hi3751V350 (Android 9, 32-bit ARM)
$apps = @(
    @{
        Name = "TizenTube Cobalt (Ad-free YouTube TV)"
        File = "cobalt-arm.apk"
        Url  = "https://github.com/reisxd/TizenTubeCobalt/releases/download/v2.0.3/cobalt-arm.apk"
    },
    @{
        Name = "TizenTube Bridge (Remaps com.google.android.youtube.tv -> TizenTube Cobalt)"
        File = "tizentube-bridge.apk"
        Url  = "https://github.com/TobiPeterG/tizentube-bridge/releases/download/v1.0.1/tizentube-bridge.apk"
    },
    @{
        Name = "TV Bro (Lightweight WebView TV Browser, geckoExcluded)"
        File = "tvbro-geckoExcluded.apk"
        Url  = "https://github.com/truefedex/tv-bro/releases/download/v3.2.0/tvbro-3.2.0-generic-geckoExcluded.apk"
    },
    @{
        Name = "LocalSend (Local Wi-Fi File Transfer)"
        File = "LocalSend-arm32v7.apk"
        Url  = "https://github.com/localsend/localsend/releases/download/v1.19.1/LocalSend-1.19.1-android-arm32v7.apk"
    },
    @{
        Name = "Fluffy (Open-Source D-pad TV File & Archive Manager)"
        File = "fluffy-armeabi-v7a.apk"
        Url  = "https://github.com/mlm-games/Fluffy/releases/download/4.7.3/fluffy-4.7.3-armeabi-v7a.apk"
    }
)

foreach ($app in $apps) {
    $dest = Join-Path $DownloadDir $app.File
    Write-Host "Downloading $($app.Name)..."
    Invoke-WebRequest -Uri $app.Url -OutFile $dest
}

if ($Install) {
    if (-not $TvHost) { throw "Pass -TvHost <tv ip> when using -Install." }
    $target = "${TvHost}:5555"
    adb connect $target
    # Uninstall stock /data YouTube so tizentube-bridge can take com.google.android.youtube.tv
    adb -s $target shell "pm uninstall com.google.android.youtube.tv 2>/dev/null || true"
    foreach ($app in $apps) {
        $dest = Join-Path $DownloadDir $app.File
        Write-Host "Installing $($app.File)..."
        adb -s $target install -r $dest
    }
    adb -s $target shell "pm grant app.fluffy android.permission.READ_EXTERNAL_STORAGE 2>/dev/null || true"
    adb -s $target shell "pm grant app.fluffy android.permission.WRITE_EXTERNAL_STORAGE 2>/dev/null || true"
    adb -s $target shell "cmd package compile -m speed -f com.phlox.tvwebbrowser"
    adb -s $target shell "cmd package compile -m speed-profile -f org.localsend.localsend_app"
    adb -s $target shell "cmd package compile -m speed-profile -f io.gh.reisxd.tizentube.cobalt"
    adb -s $target shell "cmd package compile -m speed-profile -f app.fluffy"
}

Write-Host "Done! APKs saved to $DownloadDir"
