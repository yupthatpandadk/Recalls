#!/usr/bin/env python3
"""Prepares the Android project in CI after `flutter create`.

- release signing from env vars (RECALLS_KEYSTORE, ANDROID_STORE_PASSWORD, ANDROID_KEY_PASSWORD, ANDROID_KEY_ALIAS)
- core library desugaring (needed by flutter_local_notifications)
- permissions, app name, launcher + notification icons
"""
import os
import pathlib
import re
import shutil
import sys

root = pathlib.Path(__file__).resolve().parent.parent
android = root / "android"
app = android / "app"
kts = app / "build.gradle.kts"
groovy = app / "build.gradle"


def die(msg):
    print("prepare_android: " + msg, file=sys.stderr)
    sys.exit(1)


def sub_once(text, old, new, what):
    if old not in text:
        die(f"could not find {what!r}")
    return text.replace(old, new, 1)


if kts.exists():
    g = kts.read_text()
    g = sub_once(g, "compileOptions {", "compileOptions {\n        isCoreLibraryDesugaringEnabled = true", "compileOptions")
    g = sub_once(g, "    buildTypes {", '''    signingConfigs {
        create("release") {
            storeFile = file(System.getenv("RECALLS_KEYSTORE") ?: "missing.jks")
            storeType = "PKCS12"
            storePassword = System.getenv("ANDROID_STORE_PASSWORD")
            keyAlias = System.getenv("ANDROID_KEY_ALIAS") ?: "recalls"
            keyPassword = System.getenv("ANDROID_KEY_PASSWORD")
        }
    }

    buildTypes {''', "buildTypes")
    g = sub_once(g, 'signingConfig = signingConfigs.getByName("debug")',
                 'signingConfig = signingConfigs.getByName("release")', "debug signingConfig")
    g = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 23", g)
    g += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
    kts.write_text(g)
elif groovy.exists():
    g = groovy.read_text()
    g = sub_once(g, "compileOptions {", "compileOptions {\n        coreLibraryDesugaringEnabled true", "compileOptions")
    g = sub_once(g, "    buildTypes {", '''    signingConfigs {
        release {
            storeFile file(System.getenv("RECALLS_KEYSTORE") ?: "missing.jks")
            storeType "PKCS12"
            storePassword System.getenv("ANDROID_STORE_PASSWORD")
            keyAlias System.getenv("ANDROID_KEY_ALIAS") ?: "recalls"
            keyPassword System.getenv("ANDROID_KEY_PASSWORD")
        }
    }

    buildTypes {''', "buildTypes")
    g = sub_once(g, "signingConfig signingConfigs.debug", "signingConfig signingConfigs.release", "debug signingConfig")
    g = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 23", g)
    g += '\ndependencies {\n    coreLibraryDesugaring "com.android.tools:desugar_jdk_libs:2.1.4"\n}\n'
    groovy.write_text(g)
else:
    die("no app/build.gradle(.kts) found - run flutter create first")

# Manifest: permissions + label
manifest = app / "src" / "main" / "AndroidManifest.xml"
m = manifest.read_text()
perms = [
    "android.permission.INTERNET",
    "android.permission.POST_NOTIFICATIONS",
    "android.permission.RECEIVE_BOOT_COMPLETED",
    "android.permission.ACCESS_NETWORK_STATE",
    "android.permission.CAMERA",
]
block = "".join(f'    <uses-permission android:name="{p}"/>\n' for p in perms if p not in m)
m = re.sub(r"(<manifest[^>]*>\n?)", lambda mm: mm.group(1) + block, m, count=1)
m = re.sub(r'android:label="[^"]*"', 'android:label="Recalls"', m, count=1)
# The server may run on plain http (IP:port on a hosting panel)
if "usesCleartextTraffic" not in m:
    m = m.replace("<application", '<application\n        android:usesCleartextTraffic="true"', 1)
# Let url_launcher open https links on Android 11+
view_intent = '''        <intent>
            <action android:name="android.intent.action.VIEW"/>
            <data android:scheme="https"/>
        </intent>
'''
if "android.intent.action.VIEW" not in m:
    if "<queries>" in m:
        m = m.replace("<queries>\n", "<queries>\n" + view_intent, 1)
    else:
        m = m.replace("</manifest>", "    <queries>\n" + view_intent + "    </queries>\n</manifest>")
manifest.write_text(m)

# Icons
icons = root / "assets" / "icon"
res = app / "src" / "main" / "res"
for density in ["mdpi", "hdpi", "xhdpi", "xxhdpi", "xxxhdpi"]:
    d = res / f"mipmap-{density}"
    d.mkdir(parents=True, exist_ok=True)
    shutil.copy(icons / f"ic_launcher_{density}.png", d / "ic_launcher.png")
drawable = res / "drawable"
drawable.mkdir(parents=True, exist_ok=True)
shutil.copy(icons / "ic_stat_recall.png", drawable / "ic_stat_recall.png")
# keep the notification icon from being stripped as "unused" in release builds
raw = res / "raw"
raw.mkdir(parents=True, exist_ok=True)
(raw / "keep.xml").write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<resources xmlns:tools="http://schemas.android.com/tools" tools:keep="@drawable/ic_stat_recall" />\n'
)

print("prepare_android: done")
