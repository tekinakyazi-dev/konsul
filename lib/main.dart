import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'data/favorites.dart';
import 'screens/auth_gate.dart';
import 'services/reminders.dart';
import 'theme.dart';
import 'widgets/scene.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await Future.wait([
    initializeDateFormatting('tr_TR'),
    loadThemeMode(),
    loadFavorites(),
    Supabase.initialize(url: AppConfig.supabaseUrl, publishableKey: AppConfig.supabaseKey),
  ]);
  runApp(const KonsulApp());
  Reminders.instance.init();
}

class KonsulApp extends StatelessWidget {
  const KonsulApp({super.key, this.home = const AuthGate(), this.opening = true});
  final Widget home;
  final bool opening;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeMode,
      builder: (_, mode, _) => MaterialApp(
        title: AppConfig.appName,
        debugShowCheckedModeBanner: false,
        locale: const Locale('tr', 'TR'),
        supportedLocales: const [Locale('tr', 'TR')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: mode,
        builder: (_, child) => SceneHost(opening: opening, child: child!),
        home: home,
      ),
    );
  }
}
