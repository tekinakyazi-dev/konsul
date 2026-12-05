import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../data/models.dart';
import '../data/repo.dart';
import 'shell.dart';
import 'login_screen.dart';

/// Oturum ve onay durumuna göre doğru ekranı gösterir:
/// giriş yok -> Giriş/Kayıt, onay bekliyor -> Bekleme, onaylı -> Ana ekran.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final StreamSubscription<AuthState> _sub;
  String? _uid;
  Stream<Profile?>? _profile;

  @override
  void initState() {
    super.initState();
    _setUser(Repo.instance.auth.currentUser?.id);
    _sub = Repo.instance.auth.onAuthStateChange.listen((s) {
      final uid = s.session?.user.id;
      if (uid != _uid) setState(() => _setUser(uid));
    });
  }

  void _setUser(String? uid) {
    _uid = uid;
    _profile = uid == null ? null : Repo.instance.myProfile();
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_uid == null) return const LoginScreen();
    return StreamBuilder<Profile?>(
      key: ValueKey(_uid),
      stream: _profile,
      builder: (context, snap) {
        if (snap.hasError) {
          return _Message(
            icon: Icons.wifi_off,
            title: 'Bağlantı hatası',
            text: trError(snap.error!),
          );
        }
        final p = snap.data;
        if (p == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        if (p.approved) return Shell(me: p);
        if (p.status == 'rejected') {
          return const _Message(
            icon: Icons.block,
            title: 'Üyelik onaylanmadı',
            text: 'Kaydınız yönetici tarafından onaylanmadı. Bir hata olduğunu düşünüyorsanız yöneticiyle iletişime geçin.',
          );
        }
        return _Message(
          icon: Icons.hourglass_top,
          title: 'Onay bekleniyor',
          text: 'Merhaba ${p.fullName}. Kaydınız alındı.\n\nYönetici onayladığı anda bu ekran kendiliğinden açılacak; '
              'uygulamayı kapatıp açmanıza gerek yok.',
        );
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.title, required this.text});
  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(AppConfig.appName,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800, color: cs.primary)),
                const SizedBox(height: 28),
                Icon(icon, size: 56, color: cs.primary),
                const SizedBox(height: 16),
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                Text(text, textAlign: TextAlign.center),
                const SizedBox(height: 28),
                OutlinedButton.icon(
                  onPressed: () => Repo.instance.signOut(),
                  icon: const Icon(Icons.logout),
                  label: const Text('Çıkış yap'),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
