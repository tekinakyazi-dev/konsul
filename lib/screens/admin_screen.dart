import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../util.dart';
import '../widgets/common.dart';

/// Yönetici: üyelik onayları ve üye yönetimi.
class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key, required this.me});
  final Profile me;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Üyeler'),
          bottom: const TabBar(tabs: [
            Tab(text: 'Bekleyen'),
            Tab(text: 'Onaylı'),
            Tab(text: 'Reddedilen'),
          ]),
        ),
        body: StreamBuilder<List<Profile>>(
          stream: Repo.instance.allProfiles(),
          builder: (context, snap) {
            if (snap.hasError) return ErrorView(error: snap.error!);
            if (!snap.hasData) return const SkeletonList();
            final all = snap.data!;
            Widget list(String status, String empty) {
              final items = all.where((p) => p.status == status).toList();
              if (items.isEmpty) return EmptyState(icon: Icons.how_to_reg_rounded, title: empty);
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: ListView(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    children: items.map((p) => _MemberCard(p: p, me: me)).toList(),
                  ),
                ),
              );
            }

            return TabBarView(children: [
              list('pending', 'Onay bekleyen kimse yok'),
              list('approved', 'Onaylı üye yok'),
              list('rejected', 'Reddedilen üye yok'),
            ]);
          },
        ),
      ),
    );
  }
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({required this.p, required this.me});
  final Profile p;
  final Profile me;

  Future<void> _set(BuildContext context, String status, {bool? admin}) async {
    try {
      await Repo.instance.setMemberStatus(p.id, status, makeAdmin: admin);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(trError(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isMe = p.id == me.id;
    final date = p.createdAt == null ? '' : DateFormat('d MMM yyyy HH:mm', 'tr_TR').format(p.createdAt!);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(p.display,
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            if (p.isAdmin) Chip(label: const Text('Yönetici'), backgroundColor: cs.primaryContainer),
          ]),
          Text(p.department),
          const SizedBox(height: 2),
          Text(p.email, style: TextStyle(color: cs.onSurfaceVariant)),
          if (p.phone.isNotEmpty) Text(formatPhone(p.phone), style: TextStyle(color: cs.onSurfaceVariant)),
          if (date.isNotEmpty)
            Text('Kayıt: $date', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 4, alignment: WrapAlignment.end, children: [
            if (p.phone.isNotEmpty)
              TextButton.icon(
                onPressed: () => launchUrl(Uri(scheme: 'tel', path: p.phone.replaceAll(' ', ''))),
                icon: const Icon(Icons.call, size: 18),
                label: const Text('Ara'),
              ),
            if (p.status != 'approved')
              FilledButton.icon(
                onPressed: () => _set(context, 'approved'),
                icon: const Icon(Icons.check),
                label: const Text('Onayla'),
              ),
            if (p.status != 'rejected' && !isMe)
              OutlinedButton.icon(
                onPressed: () => _set(context, 'rejected'),
                icon: const Icon(Icons.close),
                label: Text(p.status == 'approved' ? 'Erişimi kaldır' : 'Reddet'),
              ),
            if (p.status == 'approved' && !isMe)
              TextButton(
                onPressed: () => _set(context, 'approved', admin: !p.isAdmin),
                child: Text(p.isAdmin ? 'Yöneticilikten al' : 'Yönetici yap'),
              ),
          ]),
        ]),
      ),
    );
  }
}
