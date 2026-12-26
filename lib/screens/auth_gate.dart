import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../util.dart';
import '../widgets/buttons.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import '../widgets/scene.dart';
import 'login_screen.dart';
import 'shell.dart';

/// Oturum ve onay durumuna göre doğru ekranı gösterir:
/// giriş yok -> Giriş/Kayıt, onay bekliyor -> Bekleme, onaylı -> Ana ekran.
/// Ekranlar arasında sahne yerinde kalır, kamera yeni ekrana kayar.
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

  Widget _screen(AsyncSnapshot<Profile?> snap) {
    if (_uid == null) return const LoginScreen(key: ValueKey('giris'));
    // Hesap değiştiyse önceki kişinin profili bir an bile görünmesin.
    final p = snap.data?.id == _uid ? snap.data : null;
    if (snap.hasError && p == null && snap.connectionState != ConnectionState.waiting) {
      return StatusScreen(
        key: const ValueKey('hata'),
        icon: Icons.wifi_off_rounded,
        title: 'Bağlantı kurulamadı',
        text: trError(snap.error!),
        action: KButton(
            label: 'Tekrar dene',
            icon: Icons.refresh_rounded,
            onTap: () => setState(() => _profile = Repo.instance.myProfile())),
      );
    }
    if (p == null) return const _Loading(key: ValueKey('bekle'));
    if (p.approved) return Shell(key: ValueKey('ana-${p.id}'), me: p);
    if (p.status == 'rejected') {
      return const StatusScreen(
        key: ValueKey('red'),
        icon: Icons.block_rounded,
        title: 'Üyelik onaylanmadı',
        text: 'Yönetici kaydınızı onaylamadı. Bir yanlışlık olduğunu düşünüyorsanız yöneticinizle görüşün.',
      );
    }
    return StatusScreen(
      key: const ValueKey('onay'),
      icon: Icons.hourglass_top_rounded,
      title: 'Onay bekleniyor',
      text: 'Merhaba ${p.fullName}, kaydınız alındı. Yönetici onayladığı anda bu ekran kendiliğinden açılır; '
          'uygulamayı kapatıp açmanıza gerek yok.',
    );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<Profile?>(
        stream: _profile,
        builder: (context, snap) => ScreenSwap(child: _screen(snap)),
      );
}

/// Yeni ekran eskisinin üstünde belirir; eski ekran solmadığı için sahne kesilmez.
class ScreenSwap extends StatelessWidget {
  const ScreenSwap({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: calmMotion ? Duration.zero : const Duration(milliseconds: 420),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: const Threshold(0),
        child: child,
      );
}

/// Oturum var, profil okunuyor.
class _Loading extends StatelessWidget {
  const _Loading({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(
        body: CustomScrollView(physics: NeverScrollableScrollPhysics(), slivers: [
          SceneHeader(top: SizedBox.shrink(), bar: SizedBox.shrink()),
          SliverToBoxAdapter(
              child: HeaderWidth(child: Padding(padding: EdgeInsets.only(top: 16), child: SkeletonRows(count: 4)))),
        ]),
      );
}

/// Onay bekleme, ret ve bağlantı hatası ekranı.
class StatusScreen extends StatefulWidget {
  const StatusScreen({super.key, required this.icon, required this.title, required this.text, this.action});
  final IconData icon;
  final String title;
  final String text;
  final Widget? action;

  @override
  State<StatusScreen> createState() => _StatusScreenState();
}

class _StatusScreenState extends State<StatusScreen> {
  bool _settled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_settled) return;
    _settled = true;
    settleScene(context, SceneView.login(MediaQuery.sizeOf(context), sceneHour(currentShiftDate())), bar: false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: CustomScrollView(slivers: [
          const SceneHeader(top: SizedBox.shrink()),
          SliverToBoxAdapter(
            child: EmptyState(
              icon: widget.icon,
              title: widget.title,
              text: widget.text,
              action: Column(spacing: 6, children: [
                ?widget.action,
                KButton(
                    label: 'Çıkış yap',
                    icon: Icons.logout_rounded,
                    tone: KTone.tonal,
                    onTap: () => Repo.instance.signOut()),
              ]),
            ),
          ),
        ]),
      );
}
