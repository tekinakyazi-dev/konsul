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
    <gradient android:angle="315" android:startColor="#0E7C75" android:endColor="#053F3C" />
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
        android:textColor="#FFFFFF" android:textSize="15sp" android:textStyle="bold"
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
idx.write_text(h, encoding="utf-8")

man = ROOT / "web/manifest.json"
m = json.loads(man.read_text(encoding="utf-8"))
m.update({"name": f"{LABEL} – Nöbetçi Konsültan Rehberi", "short_name": LABEL,
          "description": "Nöbetçi konsültan hekim rehberi", "background_color": "#0B6E69",
          "theme_color": "#0B6E69", "lang": "tr", "start_url": "."})
man.write_text(json.dumps(m, ensure_ascii=False, indent=2), encoding="utf-8")

print("Platform dosyaları Konsül için ayarlandı.")
