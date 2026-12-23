import 'package:flutter/material.dart';

import '../config.dart';
import '../data/models.dart';
import '../data/repo.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../services/reminders.dart';
import 'admin_screen.dart';
import 'history_screen.dart';
import 'invite_screen.dart';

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
          trailing: Container(
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: PersonAvatar(name: me.fullName, size: 58),
          ),
          children: [
            if (me.isAdmin)
              Align(
                alignment: Alignment.centerLeft,
                child: const Chip(
                  avatar: Icon(Icons.verified_user_rounded, size: 18, color: brandDeep),
                  label: Text('Yönetici', style: TextStyle(color: brandDeep)),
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
                    child: Column(children: [
                      ListTile(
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
                      const Divider(indent: 56),
                      ListTile(
                        leading: Icon(Icons.history_rounded, color: cs.primary),
                        title: const Text('Değişiklik geçmişi', style: TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: const Text('Kim neyi değiştirdi · geri al'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () =>
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const HistoryScreen())),
                      ),
                    ]),
                  ),
                ],
                const SectionLabel('Paylaş'),
                Card(
                  child: ListTile(
                    leading: Icon(Icons.qr_code_2_rounded, color: cs.primary),
                    title: const Text('Davet QR kodu', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: const Text('Servis panosuna asın; okutan kayıt olsun'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InviteScreen())),
                  ),
                ),
                const SectionLabel('Hatırlatma'),
                const _ReminderCard(),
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

class _ReminderCard extends StatelessWidget {
  const _ReminderCard();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final r = Reminders.instance;
    if (!r.supported) {
      return Card(
        child: ListTile(
          leading: Icon(Icons.notifications_off_outlined, color: cs.outline),
          title: const Text('Günlük hatırlatma'),
          subtitle: const Text('Bildirimler Android uygulamasında çalışır.'),
        ),
      );
    }
    return Card(
      child: ValueListenableBuilder<bool>(
        valueListenable: r.enabled,
        builder: (context, on, _) => Column(children: [
          SwitchListTile(
            secondary: Icon(Icons.notifications_active_rounded, color: cs.primary),
            title: const Text('Günlük hatırlatma', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Sık baktığınız bölümler girilmediyse hatırlatır; hepsi doluysa o gün sessiz kalır.'),
            value: on,
            onChanged: (v) async {
              final ok = await r.setEnabled(v);
              if (!ok && v && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Bildirim izni verilmedi. Telefon ayarlarından açabilirsiniz.')));
              }
            },
          ),
          if (on) ...[
            const Divider(indent: 56),
            ValueListenableBuilder<TimeOfDay>(
              valueListenable: r.time,
              builder: (context, t, _) => ListTile(
                leading: Icon(Icons.schedule_rounded, color: cs.primary),
                title: const Text('Saat'),
                trailing: Text(t.format(context), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                onTap: () async {
                  final picked = await showTimePicker(context: context, initialTime: t);
                  if (picked != null) await r.setTime(picked);
                },
              ),
            ),
          ],
        ]),
      ),
    );
  }
}
