#!/usr/bin/env bash
# Emülatör denemesi.  asil: asıl uygulama açılıyor mu, eskisine göre ne kadar sürede.
#                     demo: uydurma verilerle bütün sekmeler, form, bölüm sayfası, geri tuşu.
# Ekran 1080x2400, yoğunluk 420 (411x914 dp).
P=com.konsulrehber.app
A=$P/com.konsul.konsul.MainActivity
S=sonuc
a() { timeout 40 adb "$@"; }
free -m >> $S/durum.txt
not() { echo "$(date +%T) $*" | tee -a $S/durum.txt; }
shot() { a shell dumpsys window | grep mCurrentFocus | tail -1 >> $S/durum.txt; a exec-out screencap -p > "$S/$1.png" && not "görüntü $1, pid=$(a shell pidof $P)"; }
tap() { a shell input tap "$1" "$2"; sleep "${3:-2.5}"; }
ac() { a shell am force-stop $P; sleep 2; not "$1: $(a shell am start -W -n $A | grep -E 'TotalTime' )"; }

a shell settings put global window_animation_scale 1
a shell settings put global hide_error_dialogs 1
sleep 45   # yeni açılan sistemin arka plan işleri bitsin
a logcat -c
adb logcat > $S/log.txt 2>&1 &
LOG=$!

if [ "$1" = asil ]; then
  a install -r eski.apk
  for i in 1 2 3; do ac "eski sürüm soğuk açılış $i"; sleep 5; done
  not "üstüne kurma: $(a install -r yeni.apk 2>&1 | tail -1)"
  ac "yeni ilk"; sleep 6
  for i in 1 2 3; do ac "yeni sürüm soğuk açılış $i"; sleep 5; done
  shot 1-giris-ekrani
  a shell input keyevent 4; sleep 2; not "geri tuşuyla çıkıldı"
  a shell am start -W -n $A | grep TotalTime | tee -a $S/durum.txt; sleep 5; shot 2-yeniden-acilis
  tap 760 1010; shot 3-kayit
  a shell settings put system accelerometer_rotation 0
  a shell settings put system user_rotation 1; sleep 4; shot 4-yatay
  a shell settings put system user_rotation 0; sleep 4; shot 5-dik
  a shell am force-stop $P; sleep 1
  (timeout 20 adb shell screenrecord --size 540x1200 --time-limit 10 /sdcard/v.mp4) & R=$!
  sleep 2; a shell am start -n $A; wait $R; a pull /sdcard/v.mp4 $S/acilis.mp4
else
  a install -r yeni.apk
  ac "demo ilk"; sleep 6; shot 1-guncel
  tap 901 2212; shot 2-profil
  tap 420 2212; shot 3-giris
  tap 500 1110 3; shot 4-form
  tap 700 1090 1.5; shot 5-form-dolu
  a shell input swipe 540 1700 540 900 300; sleep 1; tap 905 1840 2; shot 5b-sabit
  a shell input keyevent 4; sleep 2; shot 6-form-kapandi
  a shell input swipe 540 1700 540 1000 400; sleep 2; shot 7-giris-kaydir
  tap 400 1150 3; shot 8-bolum
  a shell input keyevent 4; sleep 2; shot 9-geri
  tap 180 2212; shot 10-guncel
  tap 400 1330 2; shot 11-iletisim
  a shell input keyevent 4; sleep 2
  a shell dumpsys gfxinfo $P > $S/gfx.txt
  tap 661 2212 4; shot 12-pano
  a shell input swipe 540 1700 540 700 400; sleep 2; shot 13-pano-alt
  tap 180 2212; shot 14-son
  a shell am force-stop $P; sleep 1
  (timeout 40 adb shell screenrecord --size 540x1200 --time-limit 25 /sdcard/v.mp4) & R=$!
  sleep 2; a shell am start -n $A; sleep 5; tap 420 2212; tap 661 2212; tap 901 2212; tap 180 2212; wait $R
  a pull /sdcard/v.mp4 $S/gezinti.mp4
fi
kill $LOG
grep -E "FATAL EXCEPTION|E/flutter|E flutter|Unhandled Exception|Fatal signal|ANR in $P" $S/log.txt > $S/hatalar.txt
not "hata satırı: $(wc -l < $S/hatalar.txt)"
gzip -f $S/log.txt
exit 0
