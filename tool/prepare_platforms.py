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

# ---------- Bildirim izinleri, alıcılar ve ana ekran widget'ı ----------
s = mf.read_text(encoding="utf-8")
for perm in ("android.permission.POST_NOTIFICATIONS", "android.permission.RECEIVE_BOOT_COMPLETED"):
    if perm not in s:
        s = s.replace("<application", f'<uses-permission android:name="{perm}"/>\n    <application', 1)
receivers = """
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
        <receiver android:name=".KonsulWidget" android:exported="true" android:label="Konsül nöbetçiler">
            <intent-filter>
                <action android:name="android.appwidget.action.APPWIDGET_UPDATE" />
            </intent-filter>
            <meta-data android:name="android.appwidget.provider" android:resource="@xml/konsul_widget_info" />
        </receiver>
"""
if "KonsulWidget" not in s:
    s = s.replace("</application>", receivers + "    </application>", 1)
mf.write_text(s, encoding="utf-8")

if kts.exists():
    g = kts.read_text(encoding="utf-8")
    if "isCoreLibraryDesugaringEnabled" not in g:
        g = g.replace("compileOptions {", "compileOptions {\n        isCoreLibraryDesugaringEnabled = true", 1)
        g += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
    kts.write_text(g, encoding="utf-8")

main_kt = next((ROOT / "android/app/src/main").rglob("MainActivity.kt"), None)
if main_kt is not None:
    pkg = re.search(r"^package\s+([\w.]+)", main_kt.read_text(encoding="utf-8"), re.M).group(1)
    (main_kt.parent / "KonsulWidget.kt").write_text(f"""package {pkg}

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class KonsulWidget : HomeWidgetProvider() {{
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {{
        appWidgetIds.forEach {{ id ->
            val views = RemoteViews(context.packageName, R.layout.konsul_widget).apply {{
                setTextViewText(R.id.widget_title, widgetData.getString("konsul_title", "Konsül"))
                setTextViewText(R.id.widget_body, widgetData.getString("konsul_body", "Uygulamayı bir kez açın; bugünkü nöbetçiler burada görünür."))
                setTextViewText(R.id.widget_time, widgetData.getString("konsul_time", "Dokunun, Konsül açılsın"))
                setOnClickPendingIntent(R.id.widget_root, HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java))
            }}
            appWidgetManager.updateAppWidget(id, views)
        }}
    }}
}}
""", encoding="utf-8")

res = ROOT / "android/app/src/main/res"
(res / "layout").mkdir(parents=True, exist_ok=True)
(res / "xml").mkdir(parents=True, exist_ok=True)
(res / "drawable").mkdir(parents=True, exist_ok=True)
(res / "drawable/konsul_widget_bg.xml").write_text("""<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <gradient android:angle="315" android:startColor="#0B5662" android:endColor="#06303A" />
    <corners android:radius="24dp" />
</shape>
""", encoding="utf-8")
(res / "layout/konsul_widget.xml").write_text("""<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/widget_root"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:orientation="vertical"
    android:padding="16dp"
    android:background="@drawable/konsul_widget_bg">
    <TextView android:id="@+id/widget_title"
        android:layout_width="match_parent" android:layout_height="wrap_content"
        android:textColor="#FFC95C" android:textSize="15sp" android:textStyle="bold"
        android:text="Konsül" />
    <TextView android:id="@+id/widget_body"
        android:layout_width="match_parent" android:layout_height="0dp" android:layout_weight="1"
        android:layout_marginTop="8dp" android:textColor="#F0FFFFFF" android:textSize="13sp"
        android:lineSpacingExtra="3dp" android:maxLines="8" android:ellipsize="end" />
    <TextView android:id="@+id/widget_time"
        android:layout_width="match_parent" android:layout_height="wrap_content"
        android:layout_marginTop="6dp" android:textColor="#B3FFFFFF" android:textSize="11sp" />
</LinearLayout>
""", encoding="utf-8")
(res / "xml/konsul_widget_info.xml").write_text("""<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
    android:minWidth="250dp"
    android:minHeight="110dp"
    android:targetCellWidth="4"
    android:targetCellHeight="2"
    android:updatePeriodMillis="1800000"
    android:initialLayout="@layout/konsul_widget"
    android:resizeMode="horizontal|vertical"
    android:widgetCategory="home_screen" />
""", encoding="utf-8")

# ---------- Açılış ekranı ----------
# Uygulama simgesindeki işaret (artı biçiminde yanan beş pencere) ekranın ortasında, lib/widgets/scene.dart
# içindeki _Opening.markZoom ile aynı boyda durur; Flutter'ın ilk karesi bunun aynısıdır, geçiş görünmez.
SPLASH = "#0A3440"
CELL_W, CELL_H, WIN_W, WIN_H, ZOOM = 17.0, 19.0, 10.5, 12.5, 2.2


def windows():
    """(x, y, w, h, yarıçap, renk, saydamlık) listesi; orta nokta 0,0."""
    out = []
    for c in (-1, 0, 1):
        for r in (-1, 0, 1):
            on = abs(c) + abs(r) < 2
            x, y = (c * CELL_W - WIN_W / 2) * ZOOM, (r * CELL_H - WIN_H / 2) * ZOOM
            out.append((x, y, WIN_W * ZOOM, WIN_H * ZOOM, 2.6 * ZOOM, "#FFC95C" if on else "#1B4C58", 1, on, c, r))
            if on:
                out.append((x + 1.4 * ZOOM, r * CELL_H * ZOOM, (WIN_W - 2.8) * ZOOM, (WIN_H / 2 - 1.4) * ZOOM,
                            1.6 * ZOOM, "#FFEFC2", 0.85, on, c, r))
    return out


def rounded(x, y, w, h, r):
    return (f"M{x + r:.2f},{y:.2f}h{w - 2 * r:.2f}a{r:.2f},{r:.2f} 0 0 1 {r:.2f},{r:.2f}v{h - 2 * r:.2f}"
            f"a{r:.2f},{r:.2f} 0 0 1 {-r:.2f},{r:.2f}h{-(w - 2 * r):.2f}a{r:.2f},{r:.2f} 0 0 1 {-r:.2f},{-r:.2f}"
            f"v{-(h - 2 * r):.2f}a{r:.2f},{r:.2f} 0 0 1 {r:.2f},{-r:.2f}z")


paths = "\n".join(
    f'    <path android:fillColor="{col}" android:fillAlpha="{a}" android:pathData="{rounded(x + 144, y + 144, w, h, rad)}" />'
    for x, y, w, h, rad, col, a, *_ in windows())
(res / "drawable/konsul_splash.xml").write_text(f"""<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="288dp" android:height="288dp" android:viewportWidth="288" android:viewportHeight="288">
{paths}
</vector>
""", encoding="utf-8")
for folder in ("drawable", "drawable-v21"):
    (res / folder).mkdir(exist_ok=True)
    (res / folder / "launch_background.xml").write_text("""<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@color/konsul_splash" />
    <item android:gravity="center" android:width="288dp" android:height="288dp" android:drawable="@drawable/konsul_splash" />
</layer-list>
""", encoding="utf-8")
(res / "values/konsul_colors.xml").write_text(f"""<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="konsul_splash">{SPLASH}</color>
</resources>
""", encoding="utf-8")
for folder in ("values", "values-night"):
    f = res / folder / "styles.xml"
    x = f.read_text(encoding="utf-8")
    # Flutter ilk kareyi çizene kadar beyaz ekran görünmesin
    x = x.replace("?android:colorBackground", "@color/konsul_splash")
    f.write_text(x, encoding="utf-8")
for folder, parent in (("values-v31", "Theme.Light.NoTitleBar"), ("values-night-v31", "Theme.Black.NoTitleBar")):
    (res / folder).mkdir(exist_ok=True)
    (res / folder / "styles.xml").write_text(f"""<?xml version="1.0" encoding="utf-8"?>
<resources>
    <style name="LaunchTheme" parent="@android:style/{parent}">
        <item name="android:windowBackground">@drawable/launch_background</item>
        <item name="android:windowSplashScreenBackground">@color/konsul_splash</item>
        <item name="android:windowSplashScreenAnimatedIcon">@drawable/konsul_splash</item>
    </style>
</resources>
""", encoding="utf-8")

# Android 14+ geri hareketinde önizleme
s = mf.read_text(encoding="utf-8")
if "enableOnBackInvokedCallback" not in s:
    s = s.replace("<application", '<application\n        android:enableOnBackInvokedCallback="true"', 1)
mf.write_text(s, encoding="utf-8")

# Impeller (OpenGLES) emülatörün ekran kartı sürücüsünü sekme geçişinde düşürüyor; Skia ile aynı gezinti sorunsuz.
# Flutter bu seçeneği kaldırırsa emulator.yml ile yeniden denenmeli.
s = mf.read_text(encoding="utf-8")
if "EnableImpeller" not in s:
    s = s.replace("</application>", '    <meta-data android:name="io.flutter.embedding.android.EnableImpeller" android:value="false" />\n    </application>', 1)
mf.write_text(s, encoding="utf-8")

# ---------- R8 (küçültme) koruma kuralları ----------
# home_widget -> WorkManager -> Room: oluşturulan WorkDatabase_Impl silinirse uygulama açılışta çöker.
(ROOT / "android/app/proguard-rules.pro").write_text("""
# WorkManager / Room
-keep class androidx.work.** { *; }
-keep class * extends androidx.room.RoomDatabase { *; }
-keep class androidx.room.** { *; }
-dontwarn androidx.room.paging.**
# Bildirimler (flutter_local_notifications, Gson)
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
# Ana ekran widget'ı
-keep class es.antonborri.home_widget.** { *; }
-keep class **.KonsulWidget { *; }
""", encoding="utf-8")
if kts.exists():
    g = kts.read_text(encoding="utf-8")
    if "proguard-rules.pro" not in g:
        g = re.sub(r"(release\s*\{)", r'\1\n            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")', g, count=1)
        kts.write_text(g, encoding="utf-8")

# ---------- Web ----------
idx = ROOT / "web/index.html"
h = idx.read_text(encoding="utf-8")
h = re.sub(r"<title>.*?</title>", f"<title>{LABEL} – Nöbetçi Konsültan Rehberi</title>", h, flags=re.S)
h = re.sub(r'<meta name="description" content="[^"]*">',
           '<meta name="description" content="Nöbetçi konsültan hekimler, bölüm bölüm ve canlı.">', h)
h = re.sub(r'<meta name="apple-mobile-web-app-title" content="[^"]*">',
           f'<meta name="apple-mobile-web-app-title" content="{LABEL}">', h)
h = h.replace('<html>', '<html lang="tr">', 1)
if 'id="acilis"' not in h:
    rects = "".join(
        f'<rect x="{x:.2f}" y="{y:.2f}" width="{w:.2f}" height="{hh:.2f}" rx="{rad:.2f}" fill="{col}" fill-opacity="{a}"'
        + ("" if on else f' class="k" style="animation-delay:{[-1, 1].index(c) * 0.6 + [-1, 1].index(r) * 1.2:.1f}s"') + "/>"
        for x, y, w, hh, rad, col, a, on, c, r in windows())
    h = re.sub(r"(<body[^>]*>)", lambda m: m.group(1) + f"""
  <style>
    html, body {{ background: {SPLASH}; margin: 0; }}
    #acilis {{ position: fixed; inset: 0; z-index: 9; display: grid; place-items: center; background: {SPLASH}; }}
    @media (prefers-reduced-motion: no-preference) {{
      #acilis .k {{ animation: yan 2.4s ease-in-out infinite; }}
      @keyframes yan {{ 0%, 45%, 100% {{ fill: #1B4C58; }} 20% {{ fill: #FFC95C; }} }}
    }}
  </style>
  <div id="acilis" role="status" aria-label="Konsül açılıyor"><svg width="98" height="112" viewBox="-49 -56 98 112">{rects}</svg></div>
  <script>addEventListener('flutter-first-frame', function () {{ var a = document.getElementById('acilis'); if (a) a.remove(); }});</script>
""", h, count=1)
idx.write_text(h, encoding="utf-8")

man = ROOT / "web/manifest.json"
m = json.loads(man.read_text(encoding="utf-8"))
m.update({"name": f"{LABEL} – Nöbetçi Konsültan Rehberi", "short_name": LABEL,
          "description": "Nöbetçi konsültan hekim rehberi", "background_color": SPLASH,
          "theme_color": SPLASH, "lang": "tr", "start_url": "."})
man.write_text(json.dumps(m, ensure_ascii=False, indent=2), encoding="utf-8")

print("Platform dosyaları Konsül için ayarlandı.")
