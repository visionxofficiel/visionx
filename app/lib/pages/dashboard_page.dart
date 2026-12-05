import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/access.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../data/app_store.dart';
import '../models/models.dart';
import '../widgets/common.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, required this.onNavigate});

  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final settings = store.settings;
    final now = DateTime.now();
    final firstName = (store.currentUser?.name ?? 'VisionX')
        .split(RegExp(r'\s+'))
        .first;
    final paymentsToday = store.paymentsBetween(now, now);
    final monthRevenue = store.revenueMonth;
    final monthExpenses = store.expensesMonth;
    final profit = monthRevenue - monthExpenses;
    final openOrders = store.openOrders;
    final urgent = openOrders
        .where((order) => order.priority == OrderPriority.urgente)
        .length;
    final lowStock = store.lowStockProducts;
    final activeProjects = store.activeProjects;

    String money(double value) => formatMoney(
      value,
      symbol: settings.currencySymbol,
      decimals: settings.currency == 'USD' ? 2 : 0,
    );

    String secondary(double value) =>
        '≈ ${formatMoney(settings.toSecondary(value), symbol: settings.secondarySymbol, decimals: settings.secondaryCurrency == 'USD' ? 2 : 0)}';

    final canCash = store.can(AppModule.cash);
    final canInvoices = store.can(AppModule.invoices);
    final canOrders = store.can(AppModule.orders);
    final canPos = store.can(AppModule.pos);
    final canCatalog = store.can(AppModule.catalog);
    final canTrainings = store.can(AppModule.trainings);
    final canProjects = store.can(AppModule.projects);
    final canClients = store.can(AppModule.clients);
    final canMarketing = store.can(AppModule.marketing);
    final canReports = store.can(AppModule.reports);
    final showFinance = canCash || canInvoices || canReports;
    final financeTarget = canCash
        ? 8
        : canInvoices
        ? 9
        : canOrders
        ? 2
        : canTrainings
        ? 5
        : canProjects
        ? 6
        : 1;

    final stats = <Widget>[
      if (showFinance) ...[
        StatCard(
          label: 'Recettes du jour',
          value: money(store.revenueToday),
          icon: Icons.payments_rounded,
          color: AppColors.green,
          caption:
              '${paymentsToday.length} encaissement${paymentsToday.length > 1 ? 's' : ''} aujourd’hui',
          onTap: () => onNavigate(financeTarget),
        ),
        StatCard(
          label: 'Recettes du mois',
          value: money(monthRevenue),
          icon: Icons.trending_up_rounded,
          color: AppColors.primary,
          caption: secondary(monthRevenue),
          onTap: () => onNavigate(canReports ? 1 : financeTarget),
        ),
      ],
      if (canCash) ...[
        StatCard(
          label: 'Bénéfice du mois',
          value: money(profit),
          icon: Icons.savings_rounded,
          color: profit >= 0 ? AppColors.teal : AppColors.rose,
          caption: 'Dépenses : ${money(monthExpenses)}',
          onTap: () => onNavigate(1),
        ),
        StatCard(
          label: 'Caisse attendue',
          value: money(store.todayTheoreticalCash),
          icon: Icons.account_balance_wallet_rounded,
          color: AppColors.amber,
          caption: 'Fond de caisse : ${money(store.suggestedOpeningFloat)}',
          onTap: () => onNavigate(8),
        ),
      ],
      if (showFinance)
        StatCard(
          label: 'Créances clients',
          value: money(store.totalReceivables),
          icon: Icons.pending_actions_rounded,
          color: AppColors.rose,
          caption: 'Soldes restant à recouvrer',
          onTap: () => onNavigate(canInvoices ? 9 : financeTarget),
        ),
      if (canOrders)
        StatCard(
          label: 'Commandes en cours',
          value: '${openOrders.length}',
          icon: Icons.receipt_long_rounded,
          color: AppColors.primary,
          caption: urgent > 0
              ? '$urgent urgente${urgent > 1 ? 's' : ''}'
              : 'Aucune urgence',
          onTap: () => onNavigate(2),
        ),
      if (canCatalog)
        StatCard(
          label: 'Stock faible',
          value: '${lowStock.length}',
          icon: Icons.warning_amber_rounded,
          color: lowStock.isEmpty ? AppColors.teal : AppColors.rose,
          caption: 'Produits au niveau du seuil',
          onTap: () => onNavigate(4),
        ),
      if (canProjects)
        StatCard(
          label: 'Projets actifs',
          value: '${activeProjects.length}',
          icon: Icons.rocket_launch_rounded,
          color: AppColors.violet,
          caption: canTrainings
              ? '${store.activeTrainingsCount} formations • ${store.visibleEnrollments.length} inscrits'
              : 'Projets en cours',
          onTap: () => onNavigate(6),
        ),
      if (canTrainings && !canProjects)
        StatCard(
          label: 'Formations actives',
          value: '${store.activeTrainingsCount}',
          icon: Icons.school_rounded,
          color: AppColors.cyan,
          caption: '${store.visibleEnrollments.length} inscription(s)',
          onTap: () => onNavigate(5),
        ),
      if (canMarketing)
        StatCard(
          label: 'Réseaux sociaux',
          value:
              '${store.connectedSocialAccounts}/${store.visibleSocialAccounts.length}',
          icon: Icons.campaign_rounded,
          color: AppColors.violet,
          caption:
              '${store.upcomingSocialPostsCount} publication(s) • ${store.activeCampaignsCount} campagne(s)',
          onTap: () => onNavigate(13),
        ),
    ];

    final quickActionsCard = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle(
            title: 'Actions rapides',
            subtitle: 'Les gestes de votre service',
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (canOrders)
                _QuickAction(
                  icon: Icons.add_card_rounded,
                  label: 'Commande',
                  color: AppColors.primary,
                  onTap: () => onNavigate(2),
                ),
              if (canPos)
                _QuickAction(
                  icon: Icons.shopping_cart_checkout_rounded,
                  label: 'Vente',
                  color: AppColors.teal,
                  onTap: () => onNavigate(3),
                ),
              if (canCash) ...[
                _QuickAction(
                  icon: Icons.payments_rounded,
                  label: 'Encaisser',
                  color: AppColors.green,
                  onTap: () => onNavigate(8),
                ),
                _QuickAction(
                  icon: Icons.receipt_rounded,
                  label: 'Dépense',
                  color: AppColors.rose,
                  onTap: () => onNavigate(8),
                ),
              ],
              if (canTrainings)
                _QuickAction(
                  icon: Icons.school_rounded,
                  label: 'Inscription',
                  color: AppColors.violet,
                  onTap: () => onNavigate(5),
                ),
              if (canProjects)
                _QuickAction(
                  icon: Icons.rocket_launch_rounded,
                  label: 'Projet',
                  color: AppColors.amber,
                  onTap: () => onNavigate(6),
                ),
              if (canClients)
                _QuickAction(
                  icon: Icons.person_add_alt_rounded,
                  label: 'Client',
                  color: AppColors.blue,
                  onTap: () => onNavigate(7),
                ),
              if (canMarketing)
                _QuickAction(
                  icon: Icons.campaign_rounded,
                  label: 'Marketing',
                  color: AppColors.violet,
                  onTap: () => onNavigate(13),
                ),
              if (canReports)
                _QuickAction(
                  icon: Icons.insights_rounded,
                  label: 'Rapports',
                  color: AppColors.teal,
                  onTap: () => onNavigate(1),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.lightbulb_outline_rounded,
                  size: 17,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    canCash
                        ? 'Astuce : encaissez directement depuis une commande, '
                              'une inscription ou un projet pour mettre à jour le solde.'
                        : 'Chaque création, modification ou validation est '
                              'enregistrée dans votre journal d’activité.',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(fontSize: 11, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return AppPage(
      children: [
        PageHeader(
          title: '${_greeting(now)}, $firstName',
          subtitle:
              '${_upperFirst(formatLongDate(now))} — voici la situation de VisionX.',
          actions: [
            if (canOrders)
              FilledButton.icon(
                onPressed: () => onNavigate(2),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Nouvelle commande'),
              ),
            if (canPos)
              OutlinedButton.icon(
                onPressed: () => onNavigate(3),
                icon: const Icon(Icons.point_of_sale_rounded, size: 18),
                label: const Text('Vente rapide'),
              ),
          ],
        ),
        if (store.isAdmin &&
            store.clients.isEmpty &&
            store.orders.isEmpty &&
            !store.settings.demoLoaded) ...[
          const SizedBox(height: 16),
          _WelcomeCard(
            onAddClient: () => onNavigate(7),
            onLoadDemo: () {
              final loaded = store.loadDemoData();
              showAppSnack(
                context,
                loaded
                    ? 'Données de démonstration chargées.'
                    : 'Les données de démonstration sont déjà chargées.',
              );
            },
          ),
        ],
        const SizedBox(height: 20),
        ResponsiveGrid(minItemWidth: 225, spacing: 14, children: stats),
        const SizedBox(height: 18),
        if (showFinance)
          _Columns(
            leftFlex: 5,
            rightFlex: 3,
            left: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionTitle(
                    title: 'Recettes des 7 derniers jours',
                    subtitle: 'Encaissements de votre périmètre',
                    action: canReports
                        ? TextButton(
                            onPressed: () => onNavigate(1),
                            child: const Text('Rapports'),
                          )
                        : null,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      MoneyText(
                        store.last7DaysRevenue.fold<double>(
                          0,
                          (sum, point) => sum + point.value,
                        ),
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.8,
                            ),
                      ),
                      const SizedBox(width: 10),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: SecondaryMoney(
                          store.last7DaysRevenue.fold<double>(
                            0,
                            (sum, point) => sum + point.value,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  MiniBarChart(
                    points: store.last7DaysRevenue,
                    height: 185,
                    color: AppColors.primary,
                    showValues: true,
                  ),
                ],
              ),
            ),
            right: quickActionsCard,
          )
        else
          quickActionsCard,
        if (canOrders || canCatalog) ...[
          const SizedBox(height: 18),
          if (canOrders && canCatalog)
            _Columns(
              left: _UpcomingCard(
                orders: openOrders,
                onSeeAll: () => onNavigate(2),
              ),
              right: _LowStockCard(
                products: lowStock,
                onSeeAll: () => onNavigate(4),
              ),
            )
          else if (canOrders)
            _UpcomingCard(orders: openOrders, onSeeAll: () => onNavigate(2))
          else
            _LowStockCard(products: lowStock, onSeeAll: () => onNavigate(4)),
        ],
        const SizedBox(height: 18),
        if (canProjects)
          _Columns(
            leftFlex: 4,
            rightFlex: 3,
            left: _ActivityCard(
              audits: store.sortedAudits.take(7).toList(),
              onSeeAll: () => onNavigate(11),
            ),
            right: _ProjectsCard(
              projects: activeProjects.take(3).toList(),
              onSeeAll: () => onNavigate(6),
            ),
          )
        else
          _ActivityCard(
            audits: store.sortedAudits.take(7).toList(),
            onSeeAll: () => onNavigate(11),
          ),
      ],
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({required this.onAddClient, required this.onLoadDemo});

  final VoidCallback onAddClient;
  final VoidCallback onLoadDemo;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: AppColors.primary.withValues(alpha: 0.055),
      borderColor: AppColors.primary.withValues(alpha: 0.2),
      child: Wrap(
        spacing: 18,
        runSpacing: 14,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.waving_hand_rounded,
              color: AppColors.primary,
              size: 22,
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bienvenue dans VisionX',
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  'Commencez par ajouter vos clients, ou chargez un jeu de données '
                  'de démonstration pour explorer toutes les fonctionnalités.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          FilledButton.icon(
            onPressed: onLoadDemo,
            icon: const Icon(Icons.auto_awesome_rounded, size: 17),
            label: const Text('Charger la démo'),
          ),
          OutlinedButton.icon(
            onPressed: onAddClient,
            icon: const Icon(Icons.person_add_alt_rounded, size: 17),
            label: const Text('Ajouter un client'),
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 96,
      child: Material(
        color: color.withValues(alpha: 0.075),
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 8),
            child: Column(
              children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(height: 7),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurface,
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

class _UpcomingCard extends StatelessWidget {
  const _UpcomingCard({required this.orders, required this.onSeeAll});

  final List<Order> orders;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final withDue = orders.where((order) => order.dueDate != null).toList()
      ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
    final items = withDue.take(5).toList();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            title: 'Commandes à livrer',
            subtitle: 'Échéances les plus proches',
            action: TextButton(
              onPressed: onSeeAll,
              child: const Text('Tout voir'),
            ),
          ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            const EmptyState(
              icon: Icons.event_available_rounded,
              title: 'Aucune échéance',
              message:
                  'Les commandes avec une date de livraison apparaîtront ici.',
            )
          else
            for (final order in items) ...[
              _UpcomingRow(order: order),
              if (order != items.last) const SizedBox(height: 2),
            ],
          if (items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '${withDue.length} commande(s) avec échéance',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _UpcomingRow extends StatelessWidget {
  const _UpcomingRow({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final days = daysUntil(order.dueDate);
    final color = days < 0
        ? AppColors.rose
        : days <= 2
        ? AppColors.amber
        : AppColors.teal;
    final label = days < 0
        ? '${-days} j de retard'
        : days == 0
        ? 'Aujourd’hui'
        : 'J-$days';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: orderStatusColor(order.status).withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.print_rounded,
              size: 17,
              color: orderStatusColor(order.status),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${order.number} • ${order.clientName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${order.status.label} • ${formatDate(order.dueDate)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 10.5,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusChip(label: label, color: color, dense: true),
        ],
      ),
    );
  }
}

class _LowStockCard extends StatelessWidget {
  const _LowStockCard({required this.products, required this.onSeeAll});

  final List<Product> products;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = products.take(5).toList();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            title: 'Alertes de stock',
            subtitle: 'Produits à réapprovisionner',
            action: TextButton(
              onPressed: onSeeAll,
              child: const Text('Catalogue'),
            ),
          ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            const EmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'Stock sous contrôle',
              message: 'Aucun produit n’a atteint son seuil d’alerte.',
            )
          else
            for (final product in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: AppColors.rose.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.inventory_2_rounded,
                        size: 16,
                        color: AppColors.rose,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Seuil : ${product.alertLevel} ${product.unit}(s)',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 10.5,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusChip(
                      label: '${product.stock} ${product.unit}',
                      color: product.stock == 0
                          ? AppColors.rose
                          : AppColors.amber,
                      dense: true,
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({required this.audits, required this.onSeeAll});

  final List<AuditEntry> audits;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            title: 'Dernières activités',
            subtitle: 'Journal horodaté de l’équipe',
            action: TextButton(
              onPressed: onSeeAll,
              child: const Text('Journal'),
            ),
          ),
          const SizedBox(height: 8),
          if (audits.isEmpty)
            const EmptyState(
              icon: Icons.history_rounded,
              title: 'Aucune activité',
              message: 'Les actions de l’équipe seront enregistrées ici.',
            )
          else
            for (final entry in audits)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        _moduleIcon(entry.module),
                        size: 14,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${entry.action} ',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            TextSpan(text: entry.details),
                          ],
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 11.5,
                          height: 1.35,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatDateTime(entry.date),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 9,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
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

class _ProjectsCard extends StatelessWidget {
  const _ProjectsCard({required this.projects, required this.onSeeAll});

  final List<Project> projects;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            title: 'Projets en cours',
            subtitle: 'Sites, applications et logiciels',
            action: TextButton(
              onPressed: onSeeAll,
              child: const Text('Projets'),
            ),
          ),
          const SizedBox(height: 10),
          if (projects.isEmpty)
            const EmptyState(
              icon: Icons.rocket_launch_outlined,
              title: 'Aucun projet actif',
              message:
                  'Créez un projet web ou logiciel pour suivre son avancement.',
            )
          else
            for (final project in projects)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            project.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${(project.progress * 100).round()}%',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: projectStatusColor(project.status),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${project.clientName} • ${project.type.label}${project.deadline != null ? ' • ${formatDate(project.deadline)}' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 10.5,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: project.progress.clamp(0, 1),
                        minHeight: 5,
                        backgroundColor: projectStatusColor(
                          project.status,
                        ).withValues(alpha: 0.1),
                        color: projectStatusColor(project.status),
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

class _Columns extends StatelessWidget {
  const _Columns({
    required this.left,
    required this.right,
    this.leftFlex = 1,
    this.rightFlex = 1,
  });

  final Widget left;
  final Widget right;
  final int leftFlex;
  final int rightFlex;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 980) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [left, const SizedBox(height: 16), right],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: leftFlex, child: left),
            const SizedBox(width: 16),
            Expanded(flex: rightFlex, child: right),
          ],
        );
      },
    );
  }
}

String _greeting(DateTime date) {
  if (date.hour < 12) return 'Bonjour';
  if (date.hour < 18) return 'Bon après-midi';
  return 'Bonsoir';
}

String _upperFirst(String value) {
  if (value.isEmpty) return value;
  return value.substring(0, 1).toUpperCase() + value.substring(1);
}

IconData _moduleIcon(String module) => switch (module) {
  'Commandes' => Icons.receipt_long_rounded,
  'Ventes' => Icons.point_of_sale_rounded,
  'Caisse' => Icons.payments_rounded,
  'Clients' => Icons.people_alt_rounded,
  'Formations' => Icons.school_rounded,
  'Projets' => Icons.rocket_launch_rounded,
  'Stock' || 'Catalogue' => Icons.inventory_2_rounded,
  'Factures' => Icons.description_rounded,
  'Personnel' => Icons.badge_rounded,
  'Authentification' => Icons.lock_outline_rounded,
  _ => Icons.circle_outlined,
};
