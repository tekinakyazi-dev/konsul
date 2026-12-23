import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../util.dart';
import 'board_page.dart';
import 'manage_page.dart';
import 'profile_page.dart';
import 'stats_page.dart';

/// Ana iskelet: telefonda alt menü, geniş ekranda (web) yan menü.
///  - Güncel: nöbetçi konsültanları görme (yalnızca okuma)
///  - Giriş: konsültan ekleme / düzenleme
///  - Profil: hesap, tema, yönetici işlemleri
class Shell extends StatefulWidget {
  const Shell({super.key, required this.me});
  final Profile me;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;
  DateTime _date = currentShiftDate();
  Stream<List<Profile>>? _members;

  @override
  void initState() {
    super.initState();
    if (widget.me.isAdmin) _members = Repo.instance.allProfiles();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Profile>>(
      stream: _members,
      builder: (context, snap) {
        final pending = (snap.data ?? []).where((p) => p.status == 'pending').length;
        final pages = [
          BoardPage(date: _date, onDate: (d) => setState(() => _date = d)),
          ManagePage(date: _date, onDate: (d) => setState(() => _date = d)),
          const StatsPage(),
          ProfilePage(me: widget.me, pending: pending),
        ];
        Widget profileIcon(bool selected) => Badge(
              isLabelVisible: pending > 0,
              label: Text('$pending'),
              child: Icon(selected ? Icons.person_rounded : Icons.person_outline_rounded),
            );

        return LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth >= 900;
          final body = IndexedStack(index: _tab, children: pages);
          if (wide) {
            return Scaffold(
              body: Row(children: [
                NavigationRail(
                  selectedIndex: _tab,
                  onDestinationSelected: (i) => setState(() => _tab = i),
                  labelType: NavigationRailLabelType.all,
                  leading: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.add_rounded, color: Theme.of(context).colorScheme.onPrimary, size: 34),
                    ),
                  ),
                  destinations: [
                    const NavigationRailDestination(
                        icon: Icon(Icons.dashboard_outlined),
                        selectedIcon: Icon(Icons.dashboard_rounded),
                        label: Text('Güncel')),
                    const NavigationRailDestination(
                        icon: Icon(Icons.edit_note_outlined),
                        selectedIcon: Icon(Icons.edit_note_rounded),
                        label: Text('Giriş')),
                    const NavigationRailDestination(
                        icon: Icon(Icons.insights_outlined),
                        selectedIcon: Icon(Icons.insights_rounded),
                        label: Text('Pano')),
                    NavigationRailDestination(
                        icon: profileIcon(false), selectedIcon: profileIcon(true), label: const Text('Profil')),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ]),
            );
          }
          return Scaffold(
            body: body,
            bottomNavigationBar: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: [
                const NavigationDestination(
                    icon: Icon(Icons.dashboard_outlined),
                    selectedIcon: Icon(Icons.dashboard_rounded),
                    label: 'Güncel'),
                const NavigationDestination(
                    icon: Icon(Icons.edit_note_outlined),
                    selectedIcon: Icon(Icons.edit_note_rounded),
                    label: 'Giriş'),
                const NavigationDestination(
                    icon: Icon(Icons.insights_outlined),
                    selectedIcon: Icon(Icons.insights_rounded),
                    label: 'Pano'),
                NavigationDestination(icon: profileIcon(false), selectedIcon: profileIcon(true), label: 'Profil'),
              ],
            ),
          );
        });
      },
    );
  }
}
