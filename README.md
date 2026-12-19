# Apple TV-Style Overhaul for Hisilicon Android TV (`Hi3751V350` / Android 9)

Complete, reproducible setup that transforms a low-RAM Hisilicon `Hi3751V350` (`hi352l`, Android 9 API 28, `armeabi-v7a`, `476 MB` usable RAM, `userdebug`) smart TV into a fast, clean **Apple TV-style** setup:

- **Zero-flash Direct-Boot Apple TV Launcher** (forked & modified from [`Gathin23/cleanyourtv`](https://github.com/Gathin23/cleanyourtv), MIT License) installed as a system app (`/system/app/CleanTvHome`) so Hisilicon's `VsFallbackHome` hands straight off to `CleanTvHome` at boot without flashing the stock launcher or crashing before user unlock.
- **Native Live Weather & System Stats** right on the Home screen (Open-Meteo, no API key, cached locally, pauses automatically when an app opens) + **74sp hero clock**, **5-app single-row frosted glass dock**, and **NASA ISS Aerial rotating wallpapers**.
- **Custom Minimal `▶ tv` Boot Animation** (`1.45 MB` vs `41.6 MB` stock).
- **Zero-RAM Native Remote Button Remapping** in `/vendor/build.prop` (`vs.cus.app*`) and `/vendor/usr/keylayout/Vendor_0001_Product_0001.kl` — no AccessibilityService button-mapper daemon eating scarce RAM.
- **Lightweight Open-Source TV App Stack** (`armeabi-v7a` builds suited for `476 MB` RAM).

---

## Preview

### Home Screen (74sp Clock, Live Weather, Stats, Aerial ISS Wallpaper & 5-App Frosted Dock)
![Home Screen Preview](assets/home.png)

### Ambient Clock Screensaver & Custom Boot Screen
| Clock Screensaver (`ClockActivity` / `ClockDream`) | Custom Boot Animation (`/atv/bootvideo/bootanimation.zip`) |
| :---: | :---: |
| ![Clock Screensaver](assets/screensaver.png) | ![Boot Animation Preview](assets/bootanimation.png) |

---

## Hardware & Firmware Baseline Tested

| Spec | Value |
| :--- | :--- |
| SoC / Board | Hisilicon `Hi3751V350` (`hi352l`, `bigfish`, `armeabi-v7a`) |
| Android Version | Android 9 (API 28), `userdebug`, no `dm-verity` |
| Memory | `476 MB` usable RAM + `295 MB` zram swap |
| Storage | `1.8 GB` `/data`, `1.2 GB` `/` (ext4), `44 MB` `/atv` |
| Resolution | `1280x720` (`160 dpi`) |
| Remote | `0E0E` IR (`Hi Keypad` / `Hi keyboard` `/dev/input/event0`) |

---

## Why Stock `CleanYourTV` Needs a System-App & Direct Boot Mod on Hisilicon

On `Hi3751V350` firmware, `/system/app/VsFallbackHome` (`com.vstv.fallbackhome`) intercepts boot until user unlock and looks strictly for a Home activity flagged `FLAG_SYSTEM | FLAG_UPDATED_SYSTEM_APP`.
- If you disable the stock launcher (`com.vstv.pisces.wave.launcher`) with only a user-installed `/data/app` launcher, `VsFallbackHome` loops on the loading screen until you manually press **Home**.
- Putting `CleanTvHome` in `/system/app/CleanTvHome/` with `android:directBootAware="true"` and `UserManager.isUserUnlocked()` guards inside `MainActivity.java` lets `VsFallbackHome` launch `CleanTvHome` immediately on boot (~1.9s handoff) with zero stock-launcher flash and zero Direct Boot crashes.

---

## Quick Start

> **Prebuilt APK & Boot Animation:** Grab [`CleanTvHome-release.apk`](https://github.com/TANUJDHAMA/hisilicon-appletv-tv/releases/latest) directly from **[GitHub Releases](https://github.com/TANUJDHAMA/hisilicon-appletv-tv/releases)** (also included in `prebuilt/CleanTvHome-release.apk`).

### 1. Prerequisites
- PC with **Android Platform Tools (`adb`)** on `PATH`
- **ADB over Wi-Fi** (or USB) enabled on the TV (`userdebug` build required for `adb root`)

### 2. One-Command Automatic Setup *(Recommended)*
Connect to your TV (`adb connect <TV_IP>:5555`) and run **`install-all.ps1`** — it automatically backs up your stock TV files locally, debloats bloatware, installs `CleanTvHome` as a Direct-Boot system app, pushes the Aerial wallpapers & custom boot animation, downloads & installs all 5 open-source TV apps, remaps the 4 unused remote buttons, reboots once, and compiles everything:

```powershell
git clone https://github.com/TANUJDHAMA/hisilicon-appletv-tv.git
cd hisilicon-appletv-tv
powershell -ExecutionPolicy Bypass -File .\install-all.ps1
```

*(You can also pass `-TvHost <TV_IP>`, or flags like `-SkipBootAnim`, `-SkipApps`, `-SkipRemap`, `-SkipDebloat`.)*

---

### Manual Step-by-Step Alternative (If You Prefer Step-by-Step)

#### A. Debloat, Launcher & Aerial Theme Setup
```powershell
.\scripts\setup-tv.ps1 -TvHost <TV_IP>
```
This will:
1. Disable 29 unused stock/bloat packages (`pm disable-user --user 0`) while keeping Play Store (`com.android.vending`), Play Services (`com.google.android.gms`), and Live TV (`tv.cloudwalker.channels`).
2. Tune animation scales (`0.4` / `0.5`), disable unused GPS/cellular background polling, and set `private_dns_mode=opportunistic`.
3. Install `prebuilt\CleanTvHome-release.apk` to `/system/app/CleanTvHome/` with proper `0644` permissions and SELinux `u:object_r:system_file:s0`.
4. Push `theme\config.json` and the 10 NASA ISS Earth & aurora photos (`theme\wallpapers\`) to `/sdcard/Android/data/com.gathin.tvhome/files/`.
5. Replace `/atv/bootvideo/bootanimation.zip` with the `1.45 MB` Apple TV-style animation (after creating `bootanimation.zip.bak`).
6. Reboot, set `CleanTvHome` as default Home, grant permissions, AOT-compile (`speed`), and set `ClockDream` screensaver.

#### B. Download & Install Lightweight Open-Source TV Apps
```powershell
.\scripts\download-apps.ps1 -TvHost <TV_IP> -Install
```
Installs pinned `armeabi-v7a` builds:
- **[TizenTube Cobalt](https://github.com/reisxd/TizenTubeCobalt)** (`v2.0.3`, `cobalt-arm.apk`) — Ad-free YouTube TV + SponsorBlock
- **[TizenTube Bridge](https://github.com/TobiPeterG/tizentube-bridge)** (`v1.0.1`) — Replaces stock `/data` `com.google.android.youtube.tv` so the **YouTube** remote button opens TizenTube Cobalt
- **[TV Bro](https://github.com/truefedex/tv-bro)** (`v3.2.0`, `geckoExcluded`, ~3.9 MB) — D-pad browser using built-in WebView to save RAM & storage
- **[LocalSend](https://github.com/localsend/localsend)** (`v1.19.1`, `arm32v7`) — Local Wi-Fi file/APK transfer
- **[Fluffy](https://github.com/mlm-games/Fluffy)** (`v4.7.3`, `armeabi-v7a`) — Open-source D-pad file & archive manager

#### C. Remap Unused Remote Shortcut Buttons (Zero Extra RAM)
`HiTvService` resolves `VS_APP1..20` keycodes via `vs.cus.app1..20` in `/vendor/build.prop` and `/vendor/usr/keylayout/Vendor_0001_Product_0001.kl`:
```powershell
.\scripts\remap-remote.ps1 -TvHost <TV_IP>
```
Default remapping in `scripts\remap-remote.ps1`:
- **JioHotstar** (`key 485` → `VS_APP1`, `vs.cus.app1`) → **Fluffy** (`app.fluffy`)
- **Prime Video** (`key 488` → `VS_APP4`, `vs.cus.app4`) → **TV Bro** (`com.phlox.tvwebbrowser`)
- **MX Player** (`key 387` → remapped from `VS_MOUSE` to `VS_APP12`, `vs.cus.app12`) → **MovieBox** (`com.community.mbox.tv`, pass any installed package with `-App12Package`)
- **SonyLIV** (`key 600` → `VS_APP13`, `vs.cus.app13`) → **NetMirror TV** (`com.streamhub.streamhub_app`, pass any installed package with `-App13Package`)
- **Coolita** (`vs.cus.app11`) → **Live TV Channels** *(stock)*
- **YouTube** (`vs.cus.app3`) → **TizenTube Cobalt** *(via TizenTube Bridge)*

#### D. Replace Stock Brand Boot Splash Logo *(Optional)*
On `Hi3751V350`/`Hi3751V553`, the pre-Android brand logo (`Foxsky`, etc.) lives in the `HI_DB` `LOGO_TABLE` inside `/dev/block/mmcblk0p9` (`logo`), followed by the stock Google bouncing-dots boot video (`/vendor/stream/bootvideo.mp4` when `prop.service.bootop.type=bootvideo`):
```powershell
.\bootlogo\patch-logo.ps1 -Device <TV_IP>:5555
```
This backs up your stock `512 KB` logo header locally (`bootlogo\backup\stock-logo-512k.bin`), packs `bootlogo\google-tv-splash.jpg` (`1920x1080` Baseline JPEG) with updated `LOGO_KEY_LEN` at offset `0x78`, flashes `/dev/block/by-name/logo`, and SHA256-verifies the write (use `-Restore` to revert anytime).

#### E. 512 MB RAM & TizenTube Performance Tuning
On 512 MB `Hi3751` boards (`ro.lr.ram_level=critical`), stock `/init.bigfish.rc` caps the foreground `topapp` cgroup at `170 MB` RSS (`128 MB` soft), sets aggressive `lmk` kill thresholds (`120 MB`), and leaves `tv.cloudwalker.channels` (`~19 MB`) camping in memory:
```powershell
.\scripts\tune-ram.ps1 -Device <TV_IP>:5555
```
This raises `topapp` to `320 MB` (`240 MB` soft), increases `zram0` to `75%` (`lz4`), lowers `minfree` pressure, sets `swappiness=100` / `vfs_cache_pressure=150`, restricts idle background hoarders (`appops`), and maps `vs.cus.app3` directly to `io.gh.reisxd.tizentube.cobalt`. Meanwhile `CleanTvHome` (`v1.0.3+`) also trims its wallpaper and tile drawables immediately at `TRIM_MEMORY_UI_HIDDEN` on low-RAM devices.

---

## Rebuilding `CleanTvHome` for Your Own City / Apps
The prebuilt `prebuilt\CleanTvHome-release.apk` defaults its Live Weather city to **New Delhi** (`28.6139, 77.2090`). To set your own city or dock order:
1. Clone [`Gathin23/cleanyourtv`](https://github.com/Gathin23/cleanyourtv) and apply `launcher\cleanyourtv-hisilicon.patch` + copy `launcher\modified-src\java\com\gathin\tvhome\HomeWeather.java`.
2. Edit `latitude`, `longitude`, `weather_city`, and `dock_apps` in `launcher/app/src/main/res/values/config.xml`.
3. Build with Android SDK 34 + Gradle 8.9 (`gradle assembleRelease`) and replace `prebuilt\CleanTvHome-release.apk`.

---

## Reverting to Stock
To re-enable all stock apps, restore `VsWavePiscesLauncher`, and restore `/system`, `/vendor`, and `/atv` backups:
```powershell
.\scripts\restore.ps1 -TvHost <TV_IP>
```

---

## Credits & Licenses
- Launcher base: [`Gathin23/cleanyourtv`](https://github.com/Gathin23/cleanyourtv) — MIT License (`launcher\UPSTREAM-LICENSE-MIT.txt`)
- Aerial ISS wallpapers: Public domain NASA ISS photography via `cleanyourtv/themes/aerial` (`theme\CREDITS.md`)
- Weather data: [Open-Meteo](https://open-meteo.com/) (free, no API key)
