#!/usr/bin/env bash
# Emülatörde: asıl uygulama açılıyor mu, demo baştan sona dolaşılabiliyor mu.
# Ekran 1080x2400, yoğunluk 420 (411x914 dp).
P=com.konsulrehber.app
A=$P/com.konsul.konsul.MainActivity
S=sonuc
shot() { adb exec-out screencap -p > "$S/$1.png"; }
tap() { adb shell input tap "$1" "$2"; sleep "${3:-2}"; }
durum() { echo "$1: pid=$(adb shell pidof $P)" >> $S/durum.txt; }

adb shell wm size > $S/durum.txt; adb shell wm density >> $S/durum.txt
adb logcat -c

# --- asıl uygulama: giriş ekranına kadar
adb install -r $S/asil.apk
adb shell screenrecord --size 540x1200 --time-limit 14 /sdcard/asil.mp4 &
sleep 2
adb shell am start -W -n $A >> $S/durum.txt
sleep 3; shot asil-3sn
sleep 9; shot asil-12sn
durum asil
wait
adb pull /sdcard/asil.mp4 $S/ >/dev/null
adb logcat -d > $S/asil-log.txt
# geri tuşu ve yeniden açılış
adb shell input keyevent 4; sleep 2
adb shell am start -W -n $A >> $S/durum.txt; sleep 4; shot asil-yeniden
durum asil-yeniden

# --- demo: sekmeler, form, bölüm sayfası, geri
adb uninstall $P; adb logcat -c
adb install -r $S/demo.apk
adb shell screenrecord --size 540x1200 --time-limit 60 /sdcard/demo.mp4 &
sleep 2
adb shell am start -W -n $A >> $S/durum.txt
sleep 5; shot demo-1-guncel
tap 420 2212; shot demo-2-giris
tap 661 2212; shot demo-3-pano
tap 901 2212; shot demo-4-profil
tap 180 2212
tap 400 1330 2; shot demo-5-iletisim
adb shell input keyevent 4; sleep 1
tap 420 2212
tap 500 1160 3; shot demo-6-form
tap 700 1090 1; shot demo-7-form-dolu
adb shell input keyevent 4; sleep 2
adb shell input swipe 540 1700 540 900 300; sleep 1; shot demo-8-giris-kaydir
tap 400 900 3; shot demo-9-bolum
adb shell input keyevent 4; sleep 2; shot demo-10-geri
durum demo
wait
adb pull /sdcard/demo.mp4 $S/ >/dev/null
adb logcat -d > $S/demo-log.txt
adb shell dumpsys gfxinfo $P > $S/demo-gfx.txt
grep -hE "FATAL EXCEPTION|E/flutter|Unhandled Exception|ANR in" $S/*-log.txt > $S/hatalar.txt || true
echo "hata satırı: $(wc -l < $S/hatalar.txt)" >> $S/durum.txt
cat $S/durum.txt
