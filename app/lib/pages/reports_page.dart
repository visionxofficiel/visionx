import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/access.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../data/app_store.dart';
import '../models/models.dart';
import '../services/pdf_service.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  int _period = 2;
  DateTime _customStart = startOfMonth(DateTime.now());
  DateTime _customEnd = DateTime.now();

  DateTime get _start {
    final now = DateTime.now();
    return switch (_period) {
      0 => startOfDay(now),
      1 => startOfDay(now.subtract(const Duration(days: 6))),
      2 => startOfMonth(now),
      3 => startOfMonth(DateTime(now.year, now.month - 1)),
      4 => DateTime(now.year),
      _ => startOfDay(_customStart),
    };
  }

  DateTime get _end {
    final now = DateTime.now();
    return switch (_period) {
      0 => endOfDay(now),
      1 => endOfDay(now),
      2 => endOfMonth(now),
      3 => endOfMonth(DateTime(now.year, now.month - 1)),
      4 => DateTime(now.year, 12, 31, 23, 59, 59, 999),
      _ => endOfDay(
        _customEnd.isBefore(_customStart) ? _customStart : _customEnd,
      ),
    };
  }

  String get _periodLabel => switch (_period) {
    0 => 'Aujourd’hui',
    1 => '7 derniers jours',
    2 => 'Ce mois',
    3 => 'Mois dernier',
    4 => 'Cette année',
    _ => 'Période personnalisée',
  };

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final settings = store.settings;
    final start = _start;
    final end = _end;
    final revenue = store.revenueBetween(start, end);
    final expenses = store.expensesBetweenTotal(start, end);
    final profit = revenue - expenses;
    final payments = store.paymentsBetween(start, end);
    final average = payments.isEmpty ? 0.0 : revenue / payments.length;
    final cash = payments
        .where((payment) => payment.method == PaymentMethod.especes)
        .fold<double>(0, (sum, payment) => sum + payment.amount);
    final digital = revenue - cash;
    final sourceData = store.revenueBySource(start, end);
    final methodData = store.revenueByMethod(start, end);
    final expenseData = store.expensesByCategory(start, end);
    final services = store.topServices(start, end);
    final products = store.topProducts(start, end);
    final points = store.revenueSeries(start, end);
    final canCash = store.can(AppModule.cash);
    final canInvoices = store.can(AppModule.invoices);
    final canCatalog = store.can(AppModule.catalog);
    final canOrders = store.can(AppModule.orders);
    final canProjects = store.can(AppModule.projects);

    String money(double value) => formatMoney(
      value,
      symbol: settings.currencySymbol,
      decimals: settings.currency == 'USD' ? 2 : 0,
    );

    return AppPage(
      children: [
        PageHeader(
          title: 'Rapports & analyses',
          subtitle: canCash
              ? 'Recettes, dépenses, marges et performances par activité sur la période choisie.'
              : 'Recettes, encaissements et performances de votre périmètre sur la période choisie.',
          actions: [
            FilledButton.icon(
              onPressed: () => _print(context),
              icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
              label: const Text('Exporter en PDF'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionTitle(
                title: 'Période d’analyse',
                subtitle: 'Choisissez une plage ou définissez vos dates.',
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var index = 0; index < 6; index++)
                    ChoiceChip(
                      label: Text(switch (index) {
                        0 => 'Aujourd’hui',
                        1 => '7 jours',
                        2 => 'Ce mois',
                        3 => 'Mois dernier',
                        4 => 'Cette année',
                        _ => 'Personnalisé',
                      }),
                      selected: _period == index,
                      onSelected: (_) => setState(() => _period = index),
                    ),
                ],
              ),
              if (_period == 5) ...[
                const SizedBox(height: 12),
                FormGrid(
                  children: [
                    AppDateField(
                      label: 'Du',
                      value: _customStart,
                      allowClear: false,
                      onChanged: (value) {
                        if (value != null) setState(() => _customStart = value);
                      },
                    ),
                    AppDateField(
                      label: 'Au',
                      value: _customEnd,
                      allowClear: false,
                      onChanged: (value) {
                        if (value != null) setState(() => _customEnd = value);
                      },
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              InfoBanner(
                message:
                    '$_periodLabel • ${formatPeriod(start, end)} • ${payments.length} encaissement(s)',
                icon: Icons.date_range_rounded,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 220,
          children: [
            StatCard(
              label: 'Recettes',
              value: money(revenue),
              icon: Icons.south_west_rounded,
              color: AppColors.green,
              caption: '${payments.length} encaissement(s)',
            ),
            if (canCash)
              StatCard(
                label: 'Dépenses',
                value: money(expenses),
                icon: Icons.north_east_rounded,
                color: AppColors.rose,
                caption:
                    '${store.expensesBetween(start, end).length} sortie(s)',
              ),
            if (canCash)
              StatCard(
                label: 'Bénéfice net',
                value: money(profit),
                icon: Icons.trending_up_rounded,
                color: profit >= 0 ? AppColors.primary : AppColors.rose,
                caption: profit >= 0
                    ? 'Période bénéficiaire'
                    : 'Période déficitaire',
              ),
            StatCard(
              label: 'Panier moyen',
              value: money(average),
              icon: Icons.shopping_bag_rounded,
              color: AppColors.violet,
              caption: 'Par encaissement',
            ),
            StatCard(
              label: 'Espèces',
              value: money(cash),
              icon: Icons.payments_rounded,
              color: AppColors.teal,
              caption:
                  '${revenue <= 0 ? 0 : (cash / revenue * 100).round()} % des recettes',
            ),
            StatCard(
              label: 'Mobile & banque',
              value: money(digital),
              icon: Icons.account_balance_rounded,
              color: AppColors.cyan,
              caption:
                  '${revenue <= 0 ? 0 : (digital / revenue * 100).round()} % des recettes',
            ),
          ],
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(
                title: 'Évolution des encaissements',
                subtitle: formatPeriod(start, end),
                action: StatusChip(
                  label: money(revenue),
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 16),
              MiniBarChart(
                points: points,
                height: 200,
                color: AppColors.primary,
                showValues: points.length <= 10,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 300,
          children: [
            _DistributionCard(
              title: 'Recettes par activité',
              subtitle: 'Répartition des encaissements',
              entries: [
                for (final source in PaymentSource.values)
                  _DistEntry(
                    label: source.label,
                    value: sourceData[source] ?? 0,
                    color: paymentSourceColor(source),
                    icon: _sourceIcon(source),
                  ),
              ],
              money: money,
            ),
            _DistributionCard(
              title: 'Moyens de paiement',
              subtitle: 'Comment les clients paient',
              entries: [
                for (final method in PaymentMethod.values)
                  _DistEntry(
                    label: method.label,
                    value: methodData[method] ?? 0,
                    color: paymentMethodColor(method),
                    icon: _methodIcon(method),
                  ),
              ],
              money: money,
            ),
            if (canCash)
              _DistributionCard(
                title: 'Dépenses par catégorie',
                subtitle: 'Structure des charges',
                entries: [
                  for (final category in ExpenseCategory.values)
                    _DistEntry(
                      label: category.label,
                      value: expenseData[category] ?? 0,
                      color: expenseCategoryColor(category),
                      icon: Icons.receipt_long_rounded,
                    ),
                ],
                money: money,
                emptyMessage: 'Aucune dépense sur la période.',
              ),
          ],
        ),
        if (canOrders || canCatalog) ...[
          const SizedBox(height: 18),
          ResponsiveGrid(
            minItemWidth: 320,
            children: [
              if (canOrders)
                _RankingCard(
                  title: 'Prestations les plus vendues',
                  subtitle: 'Commandes de la période',
                  icon: Icons.design_services_rounded,
                  color: AppColors.primary,
                  rows: [
                    for (final service in services)
                      _RankRow(
                        name: service.name,
                        detail: '${service.quantity} unité(s)',
                        value: money(service.revenue),
                      ),
                  ],
                  emptyMessage: 'Aucune prestation commandée sur la période.',
                ),
              if (canCatalog)
                _RankingCard(
                  title: 'Produits les plus vendus',
                  subtitle: 'Ventes du comptoir',
                  icon: Icons.inventory_2_rounded,
                  color: AppColors.teal,
                  rows: [
                    for (final product in products)
                      _RankRow(
                        name: product.name,
                        detail:
                            '${product.quantity} vendu(s) • marge ${money(product.profit)}',
                        value: money(product.revenue),
                      ),
                  ],
                  emptyMessage: 'Aucune vente de produit sur la période.',
                ),
            ],
          ),
        ],
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionTitle(
                title: 'Synthèse de la période',
                subtitle: 'Indicateurs complémentaires',
              ),
              const SizedBox(height: 14),
              ResponsiveGrid(
                minItemWidth: 200,
                spacing: 12,
                children: [
                  if (canInvoices)
                    LabelValue(
                      label: 'Total facturé (actif)',
                      value: money(
                        store.visibleInvoices
                            .where((invoice) => !invoice.cancelled)
                            .fold<double>(
                              0,
                              (sum, invoice) => sum + invoice.total,
                            ),
                      ),
                      icon: Icons.receipt_long_outlined,
                    ),
                  if (canInvoices)
                    LabelValue(
                      label: 'Créances clients',
                      value: money(store.totalReceivables),
                      icon: Icons.pending_actions_outlined,
                    ),
                  if (canCatalog)
                    LabelValue(
                      label: 'Valeur du stock',
                      value: money(store.stockValue),
                      icon: Icons.inventory_2_outlined,
                    ),
                  if (canCatalog)
                    LabelValue(
                      label: 'Marge commerciale',
                      value: money(
                        products.fold<double>(
                          0,
                          (sum, product) => sum + product.profit,
                        ),
                      ),
                      icon: Icons.savings_outlined,
                    ),
                  if (canOrders)
                    LabelValue(
                      label: 'Commandes ouvertes',
                      value: '${store.openOrders.length}',
                      icon: Icons.pending_actions_rounded,
                    ),
                  if (canProjects)
                    LabelValue(
                      label: 'Projets actifs',
                      value:
                          '${store.visibleProjects.where((project) => project.status == ProjectStatus.enCours).length}',
                      icon: Icons.rocket_launch_outlined,
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _print(BuildContext context) async {
    final store = context.read<AppStore>();
    try {
      await PdfService.printReport(store: store, start: _start, end: _end);
    } catch (error) {
      if (context.mounted) {
        showAppSnack(context, 'PDF impossible : $error', error: true);
      }
    }
  }
}

IconData _sourceIcon(PaymentSource source) => switch (source) {
  PaymentSource.commande => Icons.print_rounded,
  PaymentSource.vente => Icons.point_of_sale_rounded,
  PaymentSource.formation => Icons.school_rounded,
  PaymentSource.projet => Icons.rocket_launch_rounded,
  PaymentSource.divers => Icons.more_horiz_rounded,
};

IconData _methodIcon(PaymentMethod method) => switch (method) {
  PaymentMethod.especes => Icons.payments_rounded,
  PaymentMethod.mobileMoney => Icons.phone_android_rounded,
  PaymentMethod.carte => Icons.credit_card_rounded,
  PaymentMethod.banque => Icons.account_balance_rounded,
};

class _DistEntry {
  const _DistEntry({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final double value;
  final Color color;
  final IconData icon;
}

class _DistributionCard extends StatelessWidget {
  const _DistributionCard({
    required this.title,
    required this.subtitle,
    required this.entries,
    required this.money,
    this.emptyMessage = 'Aucune donnée sur la période.',
  });

  final String title;
  final String subtitle;
  final List<_DistEntry> entries;
  final String Function(double) money;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = entries.fold<double>(0, (sum, entry) => sum + entry.value);
    final sorted = [...entries]..sort((a, b) => b.value.compareTo(a.value));
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            title: title,
            subtitle: subtitle,
            action: StatusChip(
              label: money(total),
              color: AppColors.primary,
              dense: true,
            ),
          ),
          const SizedBox(height: 12),
          if (total <= 0)
            EmptyState(
              icon: Icons.donut_large_outlined,
              title: 'Rien à afficher',
              message: emptyMessage,
            )
          else
            for (final entry in sorted)
              if (entry.value > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(entry.icon, size: 14, color: entry.color),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              entry.label,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            money(entry.value),
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: entry.color,
                            ),
                          ),
                          const SizedBox(width: 6),
                          SizedBox(
                            width: 34,
                            child: Text(
                              '${(entry.value / total * 100).round()}%',
                              textAlign: TextAlign.right,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                fontSize: 9,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: (entry.value / total).clamp(0.0, 1.0),
                          minHeight: 5,
                          backgroundColor:
                              theme.colorScheme.surfaceContainerHighest,
                          color: entry.color,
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

class _RankRow {
  const _RankRow({
    required this.name,
    required this.detail,
    required this.value,
  });

  final String name;
  final String detail;
  final String value;
}

class _RankingCard extends StatelessWidget {
  const _RankingCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.rows,
    required this.emptyMessage,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final List<_RankRow> rows;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            title: title,
            subtitle: subtitle,
            action: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 10),
          if (rows.isEmpty)
            EmptyState(
              icon: Icons.leaderboard_outlined,
              title: 'Aucun classement',
              message: emptyMessage,
            )
          else
            for (var index = 0; index < rows.length; index++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: (index < 3 ? color : AppColors.slate).withValues(
                          alpha: 0.09,
                        ),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(
                        '${index + 1}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: index < 3 ? color : AppColors.slate,
                          fontWeight: FontWeight.w800,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rows[index].name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            rows[index].detail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontSize: 9,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      rows[index].value,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: color,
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
