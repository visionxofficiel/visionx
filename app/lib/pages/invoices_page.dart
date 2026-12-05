import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../data/app_store.dart';
import '../models/models.dart';
import '../services/pdf_service.dart';
import '../widgets/common.dart';
import '../widgets/payment_dialog.dart';

class InvoicesPage extends StatefulWidget {
  const InvoicesPage({super.key});

  @override
  State<InvoicesPage> createState() => _InvoicesPageState();
}

class _InvoicesPageState extends State<InvoicesPage> {
  final _search = TextEditingController();
  String _query = '';
  PaymentSource? _source;
  int _status = 0;

  static const _statusLabels = [
    'Toutes',
    'Payées',
    'Partielles',
    'Impayées',
    'Annulées',
  ];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _statusOf(AppStore store, Invoice invoice) {
    if (invoice.cancelled) return 'Annulées';
    final paid = store.invoicePaidAmount(invoice);
    if (paid >= invoice.total - 0.009) return 'Payées';
    if (paid > 0) return 'Partielles';
    return 'Impayées';
  }

  List<Invoice> _filtered(AppStore store) {
    final query = _query.trim().toLowerCase();
    return store.sortedInvoices.where((invoice) {
      if (_source != null && invoice.sourceType != _source) return false;
      if (_status != 0 && _statusOf(store, invoice) != _statusLabels[_status]) {
        return false;
      }
      if (query.isEmpty) return true;
      return invoice.number.toLowerCase().contains(query) ||
          invoice.clientName.toLowerCase().contains(query) ||
          invoice.clientPhone.toLowerCase().contains(query) ||
          invoice.sourceType.label.toLowerCase().contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final invoices = _filtered(store);
    final active = store.invoices
        .where((invoice) => !invoice.cancelled)
        .toList();
    final total = active.fold<double>(0, (sum, invoice) => sum + invoice.total);
    final paid = active.fold<double>(
      0,
      (sum, invoice) => sum + store.invoicePaidAmount(invoice),
    );
    final balance = active.fold<double>(
      0,
      (sum, invoice) => sum + store.invoiceBalance(invoice),
    );

    String money(double value) => formatMoney(
      value,
      symbol: store.settings.currencySymbol,
      decimals: store.settings.currency == 'USD' ? 2 : 0,
    );

    return AppPage(
      children: [
        PageHeader(
          title: 'Factures',
          subtitle:
              'Toutes les factures générées depuis les commandes, ventes, formations et projets.',
          actions: [
            OutlinedButton.icon(
              onPressed: () => _generateMissing(context),
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              label: const Text('Générer les manquantes'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 220,
          children: [
            StatCard(
              label: 'Factures actives',
              value: '${active.length}',
              icon: Icons.receipt_long_rounded,
              color: AppColors.primary,
              caption: '${store.invoices.length} facture(s) émise(s)',
            ),
            StatCard(
              label: 'Total facturé',
              value: money(total),
              icon: Icons.request_quote_rounded,
              color: AppColors.violet,
              caption: 'Hors factures annulées',
            ),
            StatCard(
              label: 'Encaissé',
              value: money(paid),
              icon: Icons.payments_rounded,
              color: AppColors.green,
              caption: 'Paiements rattachés aux factures',
            ),
            StatCard(
              label: 'Solde à recouvrer',
              value: money(balance),
              icon: Icons.pending_actions_rounded,
              color: balance <= 0 ? AppColors.teal : AppColors.rose,
              caption: 'Reste dû par les clients',
            ),
          ],
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final filters = <Widget>[
                    AppSearchField(
                      controller: _search,
                      width: constraints.maxWidth >= 760
                          ? 320
                          : double.infinity,
                      hint: 'Rechercher une facture, un client…',
                      onChanged: (value) => setState(() => _query = value),
                    ),
                    SizedBox(
                      width: 210,
                      child: AppDropdown<PaymentSource?>(
                        label: 'Source',
                        icon: Icons.category_outlined,
                        value: _source,
                        items: [
                          const DropdownMenuItem<PaymentSource?>(
                            value: null,
                            child: Text('Toutes les sources'),
                          ),
                          for (final source in PaymentSource.values)
                            DropdownMenuItem<PaymentSource?>(
                              value: source,
                              child: Text(source.label),
                            ),
                        ],
                        onChanged: (value) => setState(() => _source = value),
                      ),
                    ),
                  ];
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: filters,
                  );
                },
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var index = 0; index < _statusLabels.length; index++)
                    ChoiceChip(
                      label: Text(_statusLabels[index]),
                      selected: _status == index,
                      onSelected: (_) => setState(() => _status = index),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              if (invoices.isEmpty)
                const EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'Aucune facture',
                  message:
                      'Générez les factures depuis les commandes, ventes, formations et projets.',
                )
              else
                for (final invoice in invoices)
                  _InvoiceRow(
                    invoice: invoice,
                    status: _statusOf(store, invoice),
                    onDetails: () => _showDetails(context, invoice),
                    onPdf: () => _print(context, invoice),
                    onPay: () => _pay(context, invoice),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _generateMissing(BuildContext context) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Générer les factures manquantes',
      message:
          'VisionX va créer une facture pour chaque commande, vente, inscription et projet qui n’en possède pas encore. Les factures existantes ne seront pas modifiées.',
      confirmLabel: 'Générer',
      destructive: false,
    );
    if (!confirmed || !context.mounted) return;
    final store = context.read<AppStore>();
    var created = 0;
    var ignored = 0;
    for (final order in store.orders) {
      if (order.status == OrderStatus.annule) continue;
      if (store.invoiceFor(PaymentSource.commande, order.id) != null) continue;
      try {
        store.ensureOrderInvoice(order.id);
        created++;
      } catch (_) {
        ignored++;
      }
    }
    for (final sale in store.sales) {
      if (sale.cancelled) continue;
      if (store.invoiceFor(PaymentSource.vente, sale.id) != null) continue;
      try {
        store.ensureSaleInvoice(sale.id);
        created++;
      } catch (_) {
        ignored++;
      }
    }
    for (final enrollment in store.enrollments) {
      if (store.invoiceFor(PaymentSource.formation, enrollment.id) != null) {
        continue;
      }
      try {
        store.ensureEnrollmentInvoice(enrollment.id);
        created++;
      } catch (_) {
        ignored++;
      }
    }
    for (final project in store.projects) {
      if (project.status == ProjectStatus.annule) continue;
      if (store.invoiceFor(PaymentSource.projet, project.id) != null) continue;
      try {
        store.ensureProjectInvoice(project.id);
        created++;
      } catch (_) {
        ignored++;
      }
    }
    if (!context.mounted) return;
    showAppSnack(
      context,
      created == 0
          ? 'Aucune nouvelle facture à générer.'
          : '$created facture(s) créée(s)${ignored > 0 ? ' • $ignored ignorée(s)' : ''}.',
    );
  }

  Future<void> _print(BuildContext context, Invoice invoice) async {
    final store = context.read<AppStore>();
    try {
      await PdfService.printInvoice(
        invoice: invoice,
        settings: store.settings,
        payments: store.payments
            .where(
              (payment) =>
                  payment.sourceType == invoice.sourceType &&
                  payment.sourceId == invoice.sourceId,
            )
            .toList(),
      );
    } catch (error) {
      if (context.mounted) {
        showAppSnack(context, 'PDF impossible : $error', error: true);
      }
    }
  }

  Future<void> _pay(BuildContext context, Invoice invoice) async {
    final store = context.read<AppStore>();
    if (invoice.cancelled) {
      showAppSnack(context, 'Cette facture est annulée.', error: true);
      return;
    }
    if (invoice.sourceId.trim().isEmpty) {
      showAppSnack(context, 'Aucune activité source associée à cette facture.');
      return;
    }
    final balance = store.invoiceBalance(invoice);
    if (balance <= 0) {
      showAppSnack(context, 'Cette facture est déjà entièrement payée.');
      return;
    }
    final payment = await showPaymentDialog(
      context,
      sourceType: invoice.sourceType,
      sourceId: invoice.sourceId,
      clientName: invoice.clientName,
      label: 'Facture ${invoice.number}',
      balance: balance,
    );
    if (!context.mounted || payment == null) return;
    showPaymentRecorded(context, payment);
  }

  void _showDetails(BuildContext context, Invoice invoice) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AppDialog(
        title: 'Facture ${invoice.number}',
        subtitle:
            '${invoice.clientName} • ${invoice.sourceType.label} • ${formatDate(invoice.date)}',
        maxWidth: 800,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Fermer'),
          ),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _print(context, invoice);
            },
            icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
            label: const Text('PDF'),
          ),
          if (!invoice.cancelled)
            FilledButton.icon(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _pay(context, invoice);
              },
              icon: const Icon(Icons.payments_rounded, size: 17),
              label: const Text('Encaisser'),
            ),
        ],
        child: Consumer<AppStore>(
          builder: (context, store, _) {
            final paid = store.invoicePaidAmount(invoice);
            final balance = store.invoiceBalance(invoice);
            final payments = store.payments
                .where(
                  (payment) =>
                      payment.sourceType == invoice.sourceType &&
                      payment.sourceId == invoice.sourceId,
                )
                .toList();
            final status = invoice.cancelled
                ? 'Annulée'
                : balance <= 0
                ? 'Payée'
                : paid > 0
                ? 'Partiellement payée'
                : 'À payer';
            final color = invoice.cancelled
                ? AppColors.rose
                : balance <= 0
                ? AppColors.green
                : paid > 0
                ? AppColors.amber
                : AppColors.primary;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    StatusChip(label: status, color: color),
                    StatusChip(
                      label: invoice.sourceType.label,
                      color: AppColors.violet,
                    ),
                    StatusChip(
                      label: 'Émise par ${invoice.createdBy}',
                      color: AppColors.teal,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ResponsiveGrid(
                  minItemWidth: 200,
                  spacing: 12,
                  children: [
                    LabelValue(
                      label: 'Client',
                      value: invoice.clientName,
                      icon: Icons.person_outline_rounded,
                    ),
                    LabelValue(
                      label: 'Téléphone',
                      value: emptyDash(invoice.clientPhone),
                      icon: Icons.phone_outlined,
                    ),
                    LabelValue(
                      label: 'Date',
                      value: formatDate(invoice.date),
                      icon: Icons.event_outlined,
                    ),
                    LabelValue(
                      label: 'Référence source',
                      value: emptyDash(invoice.sourceId),
                      icon: Icons.tag_rounded,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const SectionTitle(
                  title: 'Lignes de facturation',
                  subtitle: 'Prestations, produits et montants',
                ),
                const SizedBox(height: 6),
                for (final line in invoice.lines)
                  _InvoiceLineRow(line: line, settings: store.settings),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    SizedBox(
                      width: 270,
                      child: Column(
                        children: [
                          _TotalLine(
                            label: 'Sous-total',
                            value: invoice.subtotal,
                            settings: store.settings,
                          ),
                          if (invoice.discount > 0)
                            _TotalLine(
                              label: 'Remise',
                              value: -invoice.discount,
                              settings: store.settings,
                            ),
                          const Divider(height: 16),
                          _TotalLine(
                            label: 'Total',
                            value: invoice.total,
                            settings: store.settings,
                            bold: true,
                            color: AppColors.primary,
                          ),
                          _TotalLine(
                            label: 'Payé',
                            value: paid,
                            settings: store.settings,
                            color: AppColors.green,
                          ),
                          _TotalLine(
                            label: 'Solde',
                            value: balance,
                            settings: store.settings,
                            bold: true,
                            color: balance <= 0
                                ? AppColors.green
                                : AppColors.rose,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (invoice.notes.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  LabelValue(
                    label: 'Notes',
                    value: invoice.notes,
                    icon: Icons.notes_rounded,
                    maxLines: 5,
                  ),
                ],
                if (payments.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const SectionTitle(
                    title: 'Paiements',
                    subtitle: 'Encaissements liés à cette facture',
                  ),
                  for (final payment in payments)
                    _PaymentLine(payment: payment, settings: store.settings),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _InvoiceRow extends StatelessWidget {
  const _InvoiceRow({
    required this.invoice,
    required this.status,
    required this.onDetails,
    required this.onPdf,
    required this.onPay,
  });

  final Invoice invoice;
  final String status;
  final VoidCallback onDetails;
  final VoidCallback onPdf;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final theme = Theme.of(context);
    final paid = store.invoicePaidAmount(invoice);
    final balance = store.invoiceBalance(invoice);
    final color = invoice.cancelled
        ? AppColors.rose
        : balance <= 0
        ? AppColors.green
        : paid > 0
        ? AppColors.amber
        : AppColors.primary;
    return InkWell(
      borderRadius: BorderRadius.circular(13),
      onTap: onDetails,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(Icons.receipt_long_rounded, size: 19, color: color),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${invoice.number} • ${invoice.clientName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${formatDate(invoice.date)} • ${invoice.sourceType.label} • ${invoice.createdBy}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontSize: 9.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (MediaQuery.sizeOf(context).width >= 700)
              StatusChip(label: status, color: color, dense: true),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatMoney(
                    invoice.total,
                    symbol: store.settings.currencySymbol,
                    decimals: store.settings.currency == 'USD' ? 2 : 0,
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  balance <= 0
                      ? 'Payée'
                      : 'Solde ${formatMoney(balance, symbol: store.settings.currencySymbol)}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: balance <= 0 ? AppColors.green : AppColors.rose,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            PopupMenuButton<String>(
              tooltip: 'Actions',
              onSelected: (value) {
                switch (value) {
                  case 'details':
                    onDetails();
                  case 'pdf':
                    onPdf();
                  case 'pay':
                    onPay();
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'details',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.visibility_outlined, size: 18),
                    title: Text('Voir la facture'),
                  ),
                ),
                PopupMenuItem(
                  value: 'pdf',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.picture_as_pdf_outlined, size: 18),
                    title: Text('Télécharger / imprimer'),
                  ),
                ),
                PopupMenuItem(
                  value: 'pay',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.payments_outlined, size: 18),
                    title: Text('Encaisser'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InvoiceLineRow extends StatelessWidget {
  const _InvoiceLineRow({required this.line, required this.settings});

  final InvoiceLine line;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(line.description, style: theme.textTheme.bodySmall),
          ),
          Text(
            '× ${line.quantity}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 110,
            child: Text(
              formatMoney(
                line.total,
                symbol: settings.currencySymbol,
                decimals: settings.currency == 'USD' ? 2 : 0,
              ),
              textAlign: TextAlign.right,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TotalLine extends StatelessWidget {
  const _TotalLine({
    required this.label,
    required this.value,
    required this.settings,
    this.bold = false,
    this.color,
  });

  final String label;
  final double value;
  final AppSettings settings;
  final bool bold;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Text(
            formatMoney(
              value,
              symbol: settings.currencySymbol,
              decimals: settings.currency == 'USD' ? 2 : 0,
            ),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentLine extends StatelessWidget {
  const _PaymentLine({required this.payment, required this.settings});

  final Payment payment;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          const Icon(
            Icons.check_circle_outline_rounded,
            size: 16,
            color: AppColors.green,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${payment.number} • ${payment.method.label} • ${formatDateTime(payment.date)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Text(
            formatMoney(
              payment.amount,
              symbol: settings.currencySymbol,
              decimals: settings.currency == 'USD' ? 2 : 0,
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
