// Uydurma verilerle demo: flutter run -t tool/demo_main.dart
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:konsul/data/favorites.dart';
import 'package:konsul/data/repo.dart';
import 'package:konsul/main.dart';
import 'package:konsul/screens/shell.dart';

import 'demo_data.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('tr_TR');
  favorites.value = {'Kardiyoloji'};
  Repo.instance = DemoRepo(delay: const Duration(milliseconds: 600));
  runApp(KonsulApp(home: Shell(me: me)));
}
