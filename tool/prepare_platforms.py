"""`flutter create` sonrası Android ve Web dosyalarını Konsül için ayarlar.
Birden fazla kez çalıştırılabilir (idempotent).
Kullanım:  python tool/prepare_platforms.py
"""
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
APP_ID = "com.konsulrehber.app"
LABEL = "Konsül"

# ---------- AndroidManifest ----------
mf = ROOT / "android/app/src/main/AndroidManifest.xml"
s = mf.read_text(encoding="utf-8")
s = re.sub(r'android:label="[^"]*"', f'android:label="{LABEL}"', s, count=1)
if "android.permission.INTERNET" not in s:
    s = s.replace("<application", '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)
if 'android:scheme="tel"' not in s:
    tel = ('        <intent>\n            <action android:name="android.intent.action.DIAL"/>\n'
           '            <data android:scheme="tel"/>\n        </intent>\n')
    if "<queries>" in s:
        s = s.replace("<queries>", "<queries>\n" + tel, 1)
    else:
        s = s.replace("</manifest>", "    <queries>\n" + tel + "    </queries>\n</manifest>", 1)
mf.write_text(s, encoding="utf-8")

# ---------- build.gradle(.kts): applicationId + release imzalama ----------
kts = ROOT / "android/app/build.gradle.kts"
groovy = ROOT / "android/app/build.gradle"
if kts.exists():
    g = kts.read_text(encoding="utf-8")
    g = re.sub(r'applicationId\s*=\s*"[^"]*"', f'applicationId = "{APP_ID}"', g)
    if "keystoreProperties" not in g:
        g = ("import java.io.FileInputStream\nimport java.util.Properties\n\n" + g)
        g = g.replace("android {", (
            'val keystoreProperties = Properties()\n'
            'val keystorePropertiesFile = rootProject.file("key.properties")\n'
            'if (keystorePropertiesFile.exists()) {\n'
            '    keystoreProperties.load(FileInputStream(keystorePropertiesFile))\n'
            '}\n\n'
            'android {\n'
            '    signingConfigs {\n'
            '        create("release") {\n'
            '            if (keystorePropertiesFile.exists()) {\n'
            '                keyAlias = keystoreProperties["keyAlias"] as String\n'
            '                keyPassword = keystoreProperties["keyPassword"] as String\n'
            '                storeFile = file(keystoreProperties["storeFile"] as String)\n'
            '                storePassword = keystoreProperties["storePassword"] as String\n'
            '            }\n'
            '        }\n'
            '    }\n'), 1)
        g = g.replace('signingConfig = signingConfigs.getByName("debug")',
                      'signingConfig = if (keystorePropertiesFile.exists()) signingConfigs.getByName("release") '
                      'else signingConfigs.getByName("debug")')
    kts.write_text(g, encoding="utf-8")
elif groovy.exists():
    g = groovy.read_text(encoding="utf-8")
    g = re.sub(r'applicationId\s*=?\s*"[^"]*"', f'applicationId = "{APP_ID}"', g)
    if "keystoreProperties" not in g:
        g = g.replace("android {", (
            "def keystoreProperties = new Properties()\n"
            "def keystorePropertiesFile = rootProject.file('key.properties')\n"
            "if (keystorePropertiesFile.exists()) { keystoreProperties.load(new FileInputStream(keystorePropertiesFile)) }\n\n"
            "android {\n"
            "    signingConfigs { release { if (keystorePropertiesFile.exists()) {\n"
            "        keyAlias keystoreProperties['keyAlias']; keyPassword keystoreProperties['keyPassword']\n"
            "        storeFile file(keystoreProperties['storeFile']); storePassword keystoreProperties['storePassword'] } } }\n"), 1)
        g = g.replace("signingConfig = signingConfigs.debug",
                      "signingConfig = keystorePropertiesFile.exists() ? signingConfigs.release : signingConfigs.debug")
        g = g.replace("signingConfig signingConfigs.debug",
                      "signingConfig keystorePropertiesFile.exists() ? signingConfigs.release : signingConfigs.debug")
    groovy.write_text(g, encoding="utf-8")

# ---------- Web ----------
idx = ROOT / "web/index.html"
h = idx.read_text(encoding="utf-8")
h = re.sub(r"<title>.*?</title>", f"<title>{LABEL} – Nöbetçi Konsültan Rehberi</title>", h, flags=re.S)
h = re.sub(r'<meta name="description" content="[^"]*">',
           '<meta name="description" content="Nöbetçi konsültan hekimler, bölüm bölüm ve canlı.">', h)
h = re.sub(r'<meta name="apple-mobile-web-app-title" content="[^"]*">',
           f'<meta name="apple-mobile-web-app-title" content="{LABEL}">', h)
h = h.replace('<html>', '<html lang="tr">', 1)
idx.write_text(h, encoding="utf-8")

man = ROOT / "web/manifest.json"
m = json.loads(man.read_text(encoding="utf-8"))
m.update({"name": f"{LABEL} – Nöbetçi Konsültan Rehberi", "short_name": LABEL,
          "description": "Nöbetçi konsültan hekim rehberi", "background_color": "#0B6E69",
          "theme_color": "#0B6E69", "lang": "tr", "start_url": "."})
man.write_text(json.dumps(m, ensure_ascii=False, indent=2), encoding="utf-8")

print("Platform dosyaları Konsül için ayarlandı.")
