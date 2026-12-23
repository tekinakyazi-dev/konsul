/// Supabase bağlantı bilgileri.
/// Derlerken şu şekilde verin:
///   flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co --dart-define=SUPABASE_KEY=sb_publishable_...
/// İsterseniz defaultValue kısımlarına doğrudan da yazabilirsiniz.
class AppConfig {
  static const supabaseUrl =
      String.fromEnvironment('SUPABASE_URL', defaultValue: 'https://qqszatjubvpsoeuwwkar.supabase.co');
  static const supabaseKey = String.fromEnvironment('SUPABASE_KEY',
      defaultValue: 'sb_publishable_zo6shvUo0O5q95DW6NcKZg_u9zTkcFs');

  static const appName = 'Konsül';
  static const webUrl = 'https://tekinakyazi-dev.github.io/konsul/';
  static const slogan = 'Doğru konsültan, tek dokunuşla';

  /// Nöbet günü bu saatte değişir. Örn. saat 03:00'te uygulama
  /// otomatik olarak dünkü (gece) nöbet listesini gösterir.
  static const shiftChangeHour = 8;
}
