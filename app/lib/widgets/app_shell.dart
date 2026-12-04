import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/app_store.dart';
import '../data/cloud_sync.dart';
import '../models/models.dart';
import '../pages/audit_page.dart';
import '../pages/cash_page.dart';
import '../pages/catalog_page.dart';
import '../pages/clients_page.dart';
import '../pages/dashboard_page.dart';
import '../pages/invoices_page.dart';
import '../pages/orders_page.dart';
import '../pages/pos_page.dart';
import '../pages/projects_page.dart';
import '../pages/reports_page.dart';
import '../pages/settings_page.dart';
import '../pages/staff_page.dart';
import '../pages/trainings_page.dart';
import 'common.dart';

class _NavEntry {
  const _NavEntry(this.index, this.label, this.icon, this.group);

  final int index;
  final String label;
  final IconData icon;
  final String group;
}

const _navEntries = <_NavEntry>[
  _NavEntry(0, 'Tableau de bord', Icons.dashboard_rounded, 'Pilotage'),
  _NavEntry(1, 'Rapports', Icons.insights_rounded, 'Pilotage'),
  _NavEntry(2, 'Commandes', Icons.receipt_long_rounded, 'Activité'),
  _NavEntry(3, 'Ventes', Icons.point_of_sale_rounded, 'Activité'),
  _NavEntry(4, 'Catalogue & stock', Icons.inventory_2_rounded, 'Activité'),
  _NavEntry(5, 'Formations', Icons.school_rounded, 'Activité'),
  _NavEntry(6, 'Projets', Icons.rocket_launch_rounded, 'Activité'),
  _NavEntry(7, 'Clients', Icons.people_alt_rounded, 'Activité'),
  _NavEntry(8, 'Caisse & dépenses', Icons.account_balance_wallet_rounded, 'Finances'),
  _NavEntry(9, 'Factures & reçus', Icons.description_rounded, 'Finances'),
  _NavEntry(10, 'Personnel', Icons.badge_rounded, 'Administration'),
  _NavEntry(11, 'Journal d’activité', Icons.history_rounded, 'Administration'),
  _NavEntry(12, 'Paramètres', Icons.settings_rounded, 'Administration'),
];

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  void _go(int index) {
    if (index < 0 || index >= _navEntries.length) return;
    setState(() => _index = index);
  }

  Future<void> _logout() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Se déconnecter',
      message: 'Voulez-vous fermer votre session VisionX ?',
      confirmLabel: 'Se déconnecter',
    );
    if (!confirmed) return;
    if (!mounted) return;
    await context.read<AppStore>().logout();
  }

  List<Widget> _pages() => [
        DashboardPage(onNavigate: _go),
        const ReportsPage(),
        const OrdersPage(),
        const PosPage(),
        const CatalogPage(),
        const TrainingsPage(),
        const ProjectsPage(),
        const ClientsPage(),
        const CashPage(),
        const InvoicesPage(),
        const StaffPage(),
        const AuditPage(),
        const SettingsPage(),
      ];

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1050;
    final pages = _pages();
    final current = pages[_index];
    final title = _navEntries[_index].label;

    return Scaffold(
      appBar: wide
          ? null
          : AppBar(
              title: Text(title),
              actions: [
                _CloudButton(onTap: () => _go(12)),
                const _ThemeButton(),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Déconnexion',
                  onPressed: _logout,
                  icon: const Icon(Icons.logout_rounded),
                ),
                const SizedBox(width: 8),
              ],
            ),
      drawer: wide
          ? null
          : Drawer(
              width: 286,
              backgroundColor: AppColors.sidebar,
              child: SafeArea(
                child: _Sidebar(
                  selectedIndex: _index,
                  onSelect: (index) {
                    Navigator.of(context).pop();
                    _go(index);
                  },
                  onLogout: _logout,
                ),
              ),
            ),
      body: Row(
        children: [
          if (wide)
            SizedBox(
              width: 264,
              child: _Sidebar(
                selectedIndex: _index,
                onSelect: _go,
                onLogout: _logout,
              ),
            ),
          Expanded(
            child: ColoredBox(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: current,
            ),
          ),
        ],
      ),
    );
  }
}

class _CloudButton extends StatelessWidget {
  const _CloudButton({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cloud = context.watch<CloudSync>();
    final (icon, color, label) = switch (cloud.state) {
      CloudState.online => (
          Icons.cloud_done_rounded,
          AppColors.teal,
          'Cloud synchronisé',
        ),
      CloudState.connecting => (
          Icons.cloud_sync_rounded,
          AppColors.amber,
          'Connexion au cloud…',
        ),
      CloudState.error => (
          Icons.cloud_off_rounded,
          AppColors.rose,
          cloud.lastError ?? 'Cloud indisponible',
        ),
      CloudState.disabled => (
          Icons.cloud_off_rounded,
          Colors.white38,
          'Supabase non configuré',
        ),
      CloudState.offline => (
          Icons.cloud_queue_rounded,
          Colors.white38,
          'Cloud non connecté',
        ),
    };
    return IconButton(
      tooltip: '$label — Paramètres',
      onPressed: onTap,
      icon: Icon(icon, color: color, size: 20),
    );
  }
}

class _ThemeButton extends StatelessWidget {
  const _ThemeButton();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: dark ? 'Passer en clair' : 'Passer en sombre',
      onPressed: () => store.setThemeMode(dark ? 'light' : 'dark'),
      icon: Icon(dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.selectedIndex,
    required this.onSelect,
    required this.onLogout,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final user = store.currentUser;
    final groups = <String>[];
    for (final entry in _navEntries) {
      if (!groups.contains(entry.group)) groups.add(entry.group);
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF07101F), Color(0xFF0D1C31)],
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 18, 18),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.primary, AppColors.cyan],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: const Text(
                    'VX',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'VISIONX',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          letterSpacing: 2.2,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Gestion intégrée',
                        style: TextStyle(
                          color: Colors.white38,
                          fontSize: 10,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white10, height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
              children: [
                for (final group in groups) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                    child: Text(
                      group.toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white30,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ),
                  for (final entry in _navEntries.where(
                    (entry) => entry.group == group,
                  ))
                    _NavButton(
                      entry: entry,
                      selected: entry.index == selectedIndex,
                      onTap: () => onSelect(entry.index),
                    ),
                ],
              ],
            ),
          ),
          const Divider(color: Colors.white10, height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
            child: Row(
              children: [
                InitialsAvatar(
                  name: user?.name ?? 'VX',
                  color: Colors.white,
                  size: 38,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.name ?? 'Session',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user?.role.shortLabel ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                _CloudButton(onTap: () => onSelect(12)),
                const _ThemeButton(),
                IconButton(
                  tooltip: 'Se déconnecter',
                  onPressed: onLogout,
                  icon: const Icon(
                    Icons.logout_rounded,
                    color: Colors.white54,
                    size: 19,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.entry,
    required this.selected,
    required this.onTap,
  });

  final _NavEntry entry;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? AppColors.navy : Colors.white60;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected ? Colors.white : Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          hoverColor: Colors.white.withValues(alpha: 0.06),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(entry.icon, size: 19, color: foreground),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    entry.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 12.5,
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                if (entry.index == 2)
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: selected ? AppColors.primary : AppColors.amber,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
