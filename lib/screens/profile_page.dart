import 'package:flutter/material.dart';

import '../config.dart';
import '../data/models.dart';
import '../data/repo.dart';
import '../services/reminders.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/buttons.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import '../widgets/scene.dart';
import 'admin_screen.dart';
import 'history_screen.dart';
import 'invite_screen.dart';

/// "Profil" sekmesi: hesap bilgisi, tema, yönetici işlemleri, çıkış.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.me, required this.pending, required this.scroll});
  final Profile me;
  final int pending;
  final ScrollController scroll;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> with SingleTickerProviderStateMixin, EnterMotion {
  bool _visible = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final v = TabVisible.of(context);
    if (v && !_visible) playEnter(TabVisible.directionOf(context));
    _visible = v;
  }

  void _open(Widget page) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

  Future<void> _signOut() async {
    final ok = await showTray<bool>(
      context,
      (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
          Text('Çıkış yapılsın mı?', style: Theme.of(ctx).textTheme.titleLarge),
          Text('Listeyi görmek için yeniden giriş yapmanız gerekir.',
              style: TextStyle(color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 6),
          KButton(label: 'Çıkış yap', tone: KTone.danger, onTap: () => Navigator.pop(ctx, true)),
          KButton(label: 'Vazgeç', tone: KTone.tonal, onTap: () => Navigator.pop(ctx, false)),
        ]),
      ),
    );
    if (ok == true) await Repo.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final me = widget.me, pending = widget.pending;
    return CustomScrollView(controller: widget.scroll, slivers: [
      SceneHeader(
        top: Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
            HeadTitle(child: Text(me.display)),
            Row(spacing: 10, children: [
              if (me.department.isNotEmpty) Flexible(child: HeadNote(me.department)),
              if (me.isAdmin)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: lamp, borderRadius: BorderRadius.circular(9)),
                  child: const Text('Yönetici',
                      style: TextStyle(color: lampInk, fontWeight: FontWeight.w700, fontSize: 13.5, height: 1.3)),
                ),
            ]),
          ]),
        ),
      ),
      SliverToBoxAdapter(
        child: entering(HeaderWidth(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (me.isAdmin) ...[
              const SectionLabel('Yönetim', top: 8),
              GroupTile(
                icon: Badge(
                    isLabelVisible: pending > 0, label: Text('$pending'), child: const Icon(Icons.how_to_reg_rounded)),
                title: 'Üyelik onayları',
                subtitle: pending > 0 ? '$pending kişi onay bekliyor' : 'Bekleyen başvuru yok',
                last: false,
                onTap: () => _open(AdminScreen(me: me)),
              ),
              GroupTile(
                icon: const Icon(Icons.history_rounded),
                title: 'Değişiklik geçmişi',
                subtitle: 'Kimin neyi değiştirdiğini görün, geri alın',
                first: false,
                onTap: () => _open(const HistoryScreen()),
              ),
            ],
            SectionLabel('Görünüm', top: me.isAdmin ? 22 : 8),
            ValueListenableBuilder<ThemeMode>(
              valueListenable: themeMode,
              builder: (_, mode, _) => SegmentGroup<ThemeMode>(
                height: 54,
                items: const [(ThemeMode.system, 'Sistem'), (ThemeMode.light, 'Açık'), (ThemeMode.dark, 'Koyu')],
                icons: const [Icons.contrast_rounded, Icons.light_mode_rounded, Icons.dark_mode_rounded],
                value: mode,
                onChanged: saveThemeMode,
              ),
            ),
            const SectionLabel('Hatırlatma'),
            const _Reminder(),
            const SectionLabel('Paylaş'),
            GroupTile(
              icon: const Icon(Icons.qr_code_2_rounded),
              title: 'Davet QR kodu',
              subtitle: 'Servis panosuna asın, okutan kayıt olsun',
              onTap: () => _open(const InviteScreen()),
            ),
            const SectionLabel('Hesap'),
            GroupTile(
                icon: const Icon(Icons.alternate_email_rounded), title: 'E-posta', subtitle: me.email, last: false),
            GroupTile(
              icon: const Icon(Icons.phone_rounded),
              title: 'Telefon',
              subtitle: me.phone.isEmpty ? 'Girilmemiş' : formatPhone(me.phone),
              first: false,
              last: false,
            ),
            GroupTile(
              icon: const Icon(Icons.logout_rounded),
              title: 'Çıkış yap',
              color: cs.error,
              trailing: const SizedBox.shrink(),
              first: false,
              onTap: _signOut,
            ),
            const SizedBox(height: 28),
            const Center(child: KonsulMark(size: 44)),
            const SizedBox(height: 8),
            Text('${AppConfig.appName}\n${AppConfig.slogan}',
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.onSurfaceVariant, height: 1.5, fontWeight: FontWeight.w600)),
          ]),
        )),
      ),
      SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 28)),
    ]);
  }
}

class _Reminder extends StatelessWidget {
  const _Reminder();

  @override
  Widget build(BuildContext context) {
    final r = Reminders.instance;
    if (!r.supported) {
      return const GroupTile(
        icon: Icon(Icons.notifications_off_rounded),
        title: 'Günlük hatırlatma',
        subtitle: 'Bildirimler Android uygulamasında çalışır.',
      );
    }
    Future<void> toggle(bool v) async {
      final ok = await r.setEnabled(v);
      if (!ok && v && context.mounted) {
        toast(context, 'Bildirim izni verilmedi. Telefon ayarlarından açabilirsiniz.');
      }
    }

    return ValueListenableBuilder<bool>(
      valueListenable: r.enabled,
      builder: (context, on, _) => Column(children: [
        GroupTile(
          icon: const Icon(Icons.notifications_active_rounded),
          title: 'Günlük hatırlatma',
          subtitle: 'Sabitlediğiniz bölümlerden girilmeyen varsa haber verir, hepsi doluysa o gün sessiz kalır.',
          trailing: Switch(value: on, onChanged: toggle),
          last: !on,
          onTap: () => toggle(!on),
        ),
        if (on)
          ValueListenableBuilder<TimeOfDay>(
            valueListenable: r.time,
            builder: (context, t, _) => GroupTile(
              icon: const Icon(Icons.schedule_rounded),
              title: 'Saat',
              first: false,
              trailing: Text(t.format(context),
                  style: const TextStyle(fontFamily: wide, fontWeight: FontWeight.w700, fontSize: 18)),
              onTap: () async {
                final picked = await showTimePicker(context: context, initialTime: t);
                if (picked != null) await r.setTime(picked);
              },
            ),
          ),
      ]),
    );
  }
}
