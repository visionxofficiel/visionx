import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/access.dart';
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
import '../pages/marketing_page.dart';
import '../pages/orders_page.dart';
import '../pages/pos_page.dart';
import '../pages/projects_page.dart';
import '../pages/reports_page.dart';
import '../pages/settings_page.dart';
import '../pages/staff_page.dart';
import '../pages/trainings_page.dart';
import 'common.dart';

class _NavEntry {
  const _NavEntry(this.index, this.module, this.label, this.icon, this.group);

  final int index;
  final AppModule module;
  final String label;
  final IconData icon;
  final String group;
}

const _navEntries = <_NavEntry>[
  _NavEntry(
    0,
    AppModule.dashboard,
    'Tableau de bord',
    Icons.dashboard_rounded,
    'Pilotage',
  ),
  _NavEntry(
    1,
    AppModule.reports,
    'Rapports',
    Icons.insights_rounded,
    'Pilotage',
  ),
  _NavEntry(
    2,
    AppModule.orders,
    'Commandes',
    Icons.receipt_long_rounded,
    'Activité',
  ),
  _NavEntry(
    3,
    AppModule.pos,
    'Ventes',
    Icons.point_of_sale_rounded,
    'Activité',
  ),
  _NavEntry(
    4,
    AppModule.catalog,
    'Catalogue & stock',
    Icons.inventory_2_rounded,
    'Activité',
  ),
  _NavEntry(
    5,
    AppModule.trainings,
    'Formations',
    Icons.school_rounded,
    'Activité',
  ),
  _NavEntry(
    6,
    AppModule.projects,
    'Projets',
    Icons.rocket_launch_rounded,
    'Activité',
  ),
  _NavEntry(
    7,
    AppModule.clients,
    'Clients',
    Icons.people_alt_rounded,
    'Activité',
  ),
  _NavEntry(
    8,
    AppModule.cash,
    'Caisse & dépenses',
    Icons.account_balance_wallet_rounded,
    'Finances',
  ),
  _NavEntry(
    9,
    AppModule.invoices,
    'Factures & reçus',
    Icons.description_rounded,
    'Finances',
  ),
  _NavEntry(
    13,
    AppModule.marketing,
    'Marketing & réseaux',
    Icons.campaign_rounded,
    'Communication',
  ),
  _NavEntry(
    10,
    AppModule.staff,
    'Personnel',
    Icons.badge_rounded,
    'Administration',
  ),
  _NavEntry(
    11,
    AppModule.audit,
    'Journal d’activité',
    Icons.history_rounded,
    'Administration',
  ),
  _NavEntry(
    12,
    AppModule.settings,
    'Paramètres',
    Icons.settings_rounded,
    'Administration',
  ),
];

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  void _go(int index) {
    _NavEntry? entry;
    for (final item in _navEntries) {
      if (item.index == index) {
        entry = item;
        break;
      }
    }
    if (entry == null) return;
    final store = context.read<AppStore>();
    if (!store.can(entry.module)) {
      showAppSnack(
        context,
        'Accès refusé : le module « ${entry.module.label} » ne fait pas partie du périmètre ${store.currentUser?.role.shortLabel ?? 'de votre profil'}.',
        error: true,
      );
      return;
    }
    setState(() => _index = index);
  }

  void _cloudTap() {
    final store = context.read<AppStore>();
    if (store.can(AppModule.settings)) {
      _go(12);
      return;
    }
    final cloud = context.read<CloudSync>();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('État du cloud'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(cloud.statusLabel),
            if (cloud.currentEmail != null) ...[
              const SizedBox(height: 6),
              Text('Compte : ${cloud.currentEmail}'),
            ],
            if (cloud.lastError != null) ...[
              const SizedBox(height: 6),
              Text(
                cloud.lastError!,
                style: const TextStyle(color: AppColors.rose),
              ),
            ],
            const SizedBox(height: 14),
            const Text(
              'La connexion et la synchronisation Supabase sont gérées par la Direction Générale depuis les Paramètres.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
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
    const MarketingPage(),
  ];

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1050;
    final store = context.watch<AppStore>();
    final pages = _pages();
    final visibleEntries = _navEntries
        .where((entry) => store.can(entry.module))
        .toList();
    final selected = visibleEntries.any((entry) => entry.index == _index)
        ? _index
        : visibleEntries.first.index;
    final current = pages[selected];
    final title = _navEntries
        .firstWhere((entry) => entry.index == selected)
        .label;

    return Scaffold(
      appBar: wide
          ? null
          : AppBar(
              title: Text(title),
              actions: [
                _CloudButton(onTap: _cloudTap),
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
                  selectedIndex: selected,
                  onSelect: (index) {
                    Navigator.of(context).pop();
                    _go(index);
                  },
                  onCloudTap: _cloudTap,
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
                selectedIndex: selected,
                onSelect: _go,
                onCloudTap: _cloudTap,
                onLogout: _logout,
              ),
            ),
          Expanded(
            child: ColoredBox(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                layoutBuilder: (currentChild, previousChildren) => Stack(
                  fit: StackFit.expand,
                  children: [
                    ...previousChildren,
                    if (currentChild != null) currentChild,
                  ],
                ),
                transitionBuilder: (child, animation) {
                  final position = Tween<Offset>(
                    begin: const Offset(0, 0.015),
                    end: Offset.zero,
                  ).animate(animation);
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(position: position, child: child),
                  );
                },
                child: KeyedSubtree(
                  key: ValueKey<int>(selected),
                  child: current,
                ),
              ),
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
      tooltip: '$label — état du cloud',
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
    required this.onCloudTap,
    required this.onLogout,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onCloudTap;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final user = store.currentUser;
    final entries = _navEntries
        .where((entry) => store.can(entry.module))
        .toList();
    final groups = <String>[];
    for (final entry in entries) {
      if (!groups.contains(entry.group)) groups.add(entry.group);
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF02050C), Color(0xFF07162E)],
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
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.35),
                        blurRadius: 16,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Image.asset(
                    'assets/visionx-mark.png',
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      color: AppColors.primary,
                      alignment: Alignment.center,
                      child: const Text(
                        'VX',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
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
                  for (final entry in entries.where(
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
                _CloudButton(onTap: onCloudTap),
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
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 190),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : const [],
        ),
        child: Material(
          color: Colors.transparent,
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
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (entry.index == 2)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 190),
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
      ),
    );
  }
}
