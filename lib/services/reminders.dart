import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Günlük hatırlatma bildirimi (yalnızca Android uygulamasında).
/// 7 gün ilerisi için her güne ayrı bildirim kurulur. Uygulama açılıp
/// favori bölümlerin hepsinin o gün girildiği görülürse o günün bildirimi iptal edilir.
class Reminders {
  Reminders._();
  static final instance = Reminders._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  final enabled = ValueNotifier<bool>(false);
  final time = ValueNotifier<TimeOfDay>(const TimeOfDay(hour: 9, minute: 0));

  /// Tanıtım videosu için: web'de ?demo=android ile Android ayar kartı gösterilir (bildirim kurulmaz).
  final bool demo = kIsWeb && Uri.base.queryParameters['demo'] == 'android';

  bool get supported => demo || (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  static int _id(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

  Future<void> init() async {
    if (demo) {
      enabled.value = true;
      return;
    }
    if (!supported) return;
    try {
      final p = await SharedPreferences.getInstance();
      enabled.value = p.getBool('reminder_on') ?? false;
      time.value = TimeOfDay(hour: p.getInt('reminder_h') ?? 9, minute: p.getInt('reminder_m') ?? 0);
      tzdata.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Europe/Istanbul'));
      await _plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ));
      _ready = true;
      if (enabled.value) await scheduleWeek();
    } catch (e) {
      debugPrint('Hatırlatma başlatılamadı: $e');
    }
  }

  Future<bool> setEnabled(bool on) async {
    if (demo) {
      enabled.value = on;
      return true;
    }
    if (!supported || !_ready) return false;
    if (on) {
      final granted = await _plugin
              .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
              ?.requestNotificationsPermission() ??
          true;
      if (!granted) return false;
    }
    enabled.value = on;
    (await SharedPreferences.getInstance()).setBool('reminder_on', on);
    if (on) {
      await scheduleWeek();
    } else {
      await _plugin.cancelAll();
    }
    return true;
  }

  Future<void> setTime(TimeOfDay t) async {
    time.value = t;
    if (demo) return;
    final p = await SharedPreferences.getInstance();
    await p.setInt('reminder_h', t.hour);
    await p.setInt('reminder_m', t.minute);
    if (enabled.value) await scheduleWeek();
  }

  Future<void> scheduleWeek() async {
    if (!_ready) return;
    await _plugin.cancelAll();
    final now = tz.TZDateTime.now(tz.local);
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'konsul_reminder',
        'Nöbet hatırlatmaları',
        channelDescription: 'Bölümünüzün nöbetçisi girilmemişse hatırlatır',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    for (var d = 0; d < 7; d++) {
      final day = now.add(Duration(days: d));
      final at = tz.TZDateTime(tz.local, day.year, day.month, day.day, time.value.hour, time.value.minute);
      if (at.isBefore(now)) continue;
      await _plugin.zonedSchedule(
        _id(at),
        'Bugünkü nöbetçiler girildi mi?',
        'Sık baktığınız bölümlerde eksik nöbetçi olabilir. Konsül\'ü açıp kontrol edin.',
        at,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  /// Bugünün favori bölümlerinin hepsi girildiyse bugünkü bildirimi iptal et.
  Future<void> allFilledToday(DateTime shiftDate) async {
    if (!_ready || !enabled.value) return;
    await _plugin.cancel(_id(shiftDate));
  }
}
