/// Supabase bağlantı bilgileri.
/// Derlerken şu şekilde verin:
///   flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co --dart-define=SUPABASE_ANON_KEY=eyJ...
/// İsterseniz defaultValue kısımlarına doğrudan da yazabilirsiniz.
class AppConfig {
  static const supabaseUrl =
      String.fromEnvironment('SUPABASE_URL', defaultValue: 'https://qqszatjubvpsoeuwwkar.supabase.co');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY',
      defaultValue:
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InFxc3phdGp1YnZwc29ldXd3a2FyIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTY0NjE1NjIsImV4cCI6MjExMjAzNzU2Mn0.ciQ24QCI6pqagXoAZuaU2YIv8j8rARvz4WOsBHaSLxg');

  static const appName = 'Konsül';
  static const slogan = 'Doğru konsültan, tek dokunuşla';

  /// Nöbet günü bu saatte değişir. Örn. saat 03:00'te uygulama
  /// otomatik olarak dünkü (gece) nöbet listesini gösterir.
  static const shiftChangeHour = 8;
}
