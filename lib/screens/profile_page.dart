import 'package:flutter/material.dart';

import '../config.dart';
import '../data/models.dart';
import '../data/repo.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/common.dart';
import 'admin_screen.dart';

/// "Profil" sekmesi: hesap bilgisi, tema, yönetici işlemleri, çıkış.
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key, required this.me, required this.pending});
  final Profile me;
  final int pending;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        GradientHeader(
          title: me.display,
          subtitle: [me.department, me.email].where((s) => s.isNotEmpty).join(' · '),
          trailing: CircleAvatar(
            radius: 30,
            backgroundColor: Colors.white,
            child: Text(initials(me.fullName),
                style: const TextStyle(color: brandDeep, fontWeight: FontWeight.w800, fontSize: 20)),
          ),
          children: [
            if (me.isAdmin)
              Align(
                alignment: Alignment.centerLeft,
                child: Chip(
                  avatar: const Icon(Icons.verified_user_rounded, size: 18, color: brandDeep),
                  label: const Text('Yönetici', style: TextStyle(color: brandDeep)),
                  backgroundColor: Colors.white,
                  side: BorderSide.none,
                ),
              ),
          ],
        ),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (me.isAdmin) ...[
                  const SectionLabel('Yönetim'),
                  Card(
                    child: ListTile(
                      leading: Badge(
                        isLabelVisible: pending > 0,
                        label: Text('$pending'),
                        child: Icon(Icons.how_to_reg_rounded, color: cs.primary),
                      ),
                      title: const Text('Üyelik onayları', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(pending > 0 ? '$pending kişi onay bekliyor' : 'Bekleyen başvuru yok'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.push(
                          context, MaterialPageRoute(builder: (_) => AdminScreen(me: me))),
                    ),
                  ),
                ],
                const SectionLabel('Görünüm'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: ValueListenableBuilder<ThemeMode>(
                      valueListenable: themeMode,
                      builder: (_, mode, _) => SegmentedButton<ThemeMode>(
                        segments: const [
                          ButtonSegment(
                              value: ThemeMode.system, label: Text('Sistem'), icon: Icon(Icons.brightness_auto)),
                          ButtonSegment(value: ThemeMode.light, label: Text('Açık'), icon: Icon(Icons.light_mode)),
                          ButtonSegment(value: ThemeMode.dark, label: Text('Koyu'), icon: Icon(Icons.dark_mode)),
                        ],
                        selected: {mode},
                        onSelectionChanged: (s) => saveThemeMode(s.first),
                      ),
                    ),
                  ),
                ),
                const SectionLabel('Hesap'),
                Card(
                  child: Column(children: [
                    ListTile(
                      leading: Icon(Icons.phone_outlined, color: cs.primary),
                      title: const Text('Telefon'),
                      subtitle: Text(me.phone.isEmpty ? '-' : me.phone),
                    ),
                    const Divider(indent: 56),
                    ListTile(
                      leading: Icon(Icons.logout_rounded, color: cs.error),
                      title: Text('Çıkış yap', style: TextStyle(color: cs.error, fontWeight: FontWeight.w700)),
                      onTap: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Çıkış yapılsın mı?'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
                              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Çıkış yap')),
                            ],
                          ),
                        );
                        if (ok == true) await Repo.instance.signOut();
                      },
                    ),
                  ]),
                ),
                const SizedBox(height: 24),
                Text('${AppConfig.appName} · ${AppConfig.slogan}',
                    textAlign: TextAlign.center, style: TextStyle(color: cs.outline, fontSize: 12)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
