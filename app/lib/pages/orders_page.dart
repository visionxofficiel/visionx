import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../data/app_store.dart';
import '../models/models.dart';
import '../services/pdf_service.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';
import '../widgets/payment_dialog.dart';

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  final _search = TextEditingController();
  String _query = '';
  OrderStatus? _status;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Order> _filtered(AppStore store) {
    final query = _query.trim().toLowerCase();
    return store.sortedOrders.where((order) {
      if (_status != null && order.status != _status) return false;
      if (query.isEmpty) return true;
      return order.number.toLowerCase().contains(query) ||
          order.clientName.toLowerCase().contains(query) ||
          order.clientPhone.toLowerCase().contains(query) ||
          order.assignedTo.toLowerCase().contains(query) ||
          order.lines.any(
            (line) => line.description.toLowerCase().contains(query),
          );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final orders = _filtered(store);
    final open = store.openOrders;
    final urgent = open
        .where((order) => order.priority == OrderPriority.urgente)
        .length;
    final late = open
        .where((order) => order.dueDate != null && daysUntil(order.dueDate) < 0)
        .length;
    final openValue = open.fold<double>(0, (sum, order) => sum + order.total);

    String money(double value) => formatMoney(
      value,
      symbol: store.settings.currencySymbol,
      decimals: store.settings.currency == 'USD' ? 2 : 0,
    );

    return AppPage(
      children: [
        PageHeader(
          title: 'Commandes',
          subtitle:
              'Impression, photocopie, saisie, finition et graphisme : suivez chaque travaux jusqu’à la livraison.',
          actions: [
            FilledButton.icon(
              onPressed: () => _openForm(context),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Nouvelle commande'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 220,
          children: [
            StatCard(
              label: 'Commandes ouvertes',
              value: '${open.length}',
              icon: Icons.receipt_long_rounded,
              color: AppColors.primary,
              caption: '${orders.length} affichée(s) selon les filtres',
            ),
            StatCard(
              label: 'Urgences',
              value: '$urgent',
              icon: Icons.priority_high_rounded,
              color: urgent > 0 ? AppColors.rose : AppColors.teal,
              caption: '$late commande(s) en retard',
            ),
            StatCard(
              label: 'Valeur en carnet',
              value: money(openValue),
              icon: Icons.request_quote_rounded,
              color: AppColors.violet,
              caption: 'Total des commandes non livrées',
            ),
            StatCard(
              label: 'À encaisser',
              value: money(
                open.fold<double>(
                  0,
                  (sum, order) =>
                      sum +
                      (order.total -
                              store.paidFor(PaymentSource.commande, order.id))
                          .clamp(0, double.infinity),
                ),
              ),
              icon: Icons.payments_rounded,
              color: AppColors.amber,
              caption: 'Soldes restant sur commandes',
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
                  final filter = AppDropdown<OrderStatus?>(
                    label: 'Statut',
                    icon: Icons.filter_alt_rounded,
                    value: _status,
                    items: [
                      const DropdownMenuItem<OrderStatus?>(
                        value: null,
                        child: Text('Tous les statuts'),
                      ),
                      for (final status in OrderStatus.values)
                        DropdownMenuItem<OrderStatus?>(
                          value: status,
                          child: Text(status.label),
                        ),
                    ],
                    onChanged: (value) => setState(() => _status = value),
                  );
                  if (constraints.maxWidth >= 640) {
                    return Row(
                      children: [
                        AppSearchField(
                          controller: _search,
                          hint:
                              'Rechercher une commande, un client, un travail…',
                          onChanged: (value) => setState(() => _query = value),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(width: 220, child: filter),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppSearchField(
                        controller: _search,
                        width: double.infinity,
                        hint: 'Rechercher une commande…',
                        onChanged: (value) => setState(() => _query = value),
                      ),
                      const SizedBox(height: 10),
                      filter,
                    ],
                  );
                },
              ),
              const SizedBox(height: 14),
              if (orders.isEmpty)
                const EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'Aucune commande',
                  message:
                      'Créez une commande pour suivre la production et les encaissements.',
                )
              else
                for (final order in orders)
                  _OrderRow(
                    order: order,
                    onDetails: () => _showDetails(context, order),
                    onEdit: () => _openForm(context, order: order),
                    onStatus: () => _changeStatus(context, order),
                    onPay: () => _pay(context, order),
                    onPdf: () => _printOrder(context, order),
                    onDelete: () => _delete(context, order),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openForm(BuildContext context, {Order? order}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _OrderFormDialog(order: order),
    );
    if (!context.mounted || saved != true) return;
    showAppSnack(
      context,
      order == null ? 'Commande créée avec succès.' : 'Commande mise à jour.',
    );
  }

  Future<void> _changeStatus(BuildContext context, Order order) async {
    final selected = await showDialog<OrderStatus>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text('Statut de ${order.number}'),
        children: [
          for (final status in OrderStatus.values)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop(status),
              child: Row(
                children: [
                  Icon(Icons.circle, size: 12, color: orderStatusColor(status)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(status.label)),
                  if (status == order.status)
                    const Icon(Icons.check_rounded, size: 18),
                ],
              ),
            ),
        ],
      ),
    );
    if (!context.mounted || selected == null) return;
    context.read<AppStore>().setOrderStatus(order.id, selected);
    showAppSnack(context, 'Statut mis à jour : ${selected.label}.');
  }

  Future<void> _pay(BuildContext context, Order order) async {
    final store = context.read<AppStore>();
    final balance = store.remainingFor(PaymentSource.commande, order.id);
    if (balance <= 0) {
      showAppSnack(context, 'Cette commande est déjà entièrement réglée.');
      return;
    }
    final payment = await showPaymentDialog(
      context,
      sourceType: PaymentSource.commande,
      sourceId: order.id,
      clientId: order.clientId,
      clientName: order.clientName,
      label: 'Commande ${order.number}',
      balance: balance,
    );
    if (!context.mounted || payment == null) return;
    showPaymentRecorded(context, payment);
  }

  Future<void> _printOrder(BuildContext context, Order order) async {
    final store = context.read<AppStore>();
    final payments = store.payments
        .where(
          (payment) =>
              payment.sourceType == PaymentSource.commande &&
              payment.sourceId == order.id,
        )
        .toList();
    try {
      await PdfService.printOrder(
        order: order,
        settings: store.settings,
        payments: payments,
      );
    } catch (error) {
      if (context.mounted) {
        showAppSnack(context, 'PDF impossible : $error', error: true);
      }
    }
  }

  Future<void> _delete(BuildContext context, Order order) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer la commande',
      message:
          'Supprimer « ${order.number} » ? La suppression est refusée si la commande '
          'a déjà reçu un paiement ou possède une facture.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final deleted = context.read<AppStore>().deleteOrder(order.id);
    if (!context.mounted) return;
    showAppSnack(
      context,
      deleted
          ? 'Commande supprimée.'
          : 'Suppression impossible : des paiements ou une facture existent.',
      error: !deleted,
    );
  }

  void _showDetails(BuildContext context, Order order) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AppDialog(
        title: 'Commande ${order.number}',
        subtitle:
            '${order.clientName} • créée le ${formatDateTime(order.createdAt)}',
        maxWidth: 820,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Fermer'),
          ),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _printOrder(context, order);
            },
            icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
            label: const Text('Bon PDF'),
          ),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _openForm(context, order: order);
            },
            icon: const Icon(Icons.edit_rounded, size: 17),
            label: const Text('Modifier'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _pay(context, order);
            },
            icon: const Icon(Icons.payments_rounded, size: 17),
            label: const Text('Encaisser'),
          ),
        ],
        child: Consumer<AppStore>(
          builder: (context, store, _) {
            final paid = store.paidFor(PaymentSource.commande, order.id);
            final balance = (order.total - paid)
                .clamp(0, double.infinity)
                .toDouble();
            final payments = store.payments
                .where(
                  (payment) =>
                      payment.sourceType == PaymentSource.commande &&
                      payment.sourceId == order.id,
                )
                .toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    StatusChip(
                      label: order.status.label,
                      color: orderStatusColor(order.status),
                    ),
                    StatusChip(
                      label: order.priority.label,
                      color: orderPriorityColor(order.priority),
                      icon: Icons.flag_rounded,
                    ),
                    StatusChip(
                      label: order.dueDate == null
                          ? 'Sans échéance'
                          : 'Livraison ${formatDate(order.dueDate)}',
                      color:
                          order.dueDate != null &&
                              daysUntil(order.dueDate) < 0 &&
                              order.isOpen
                          ? AppColors.rose
                          : AppColors.teal,
                      icon: Icons.event_rounded,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ResponsiveGrid(
                  minItemWidth: 200,
                  spacing: 12,
                  children: [
                    LabelValue(
                      label: 'Client',
                      value: order.clientName,
                      icon: Icons.person_outline_rounded,
                    ),
                    LabelValue(
                      label: 'Téléphone',
                      value: emptyDash(order.clientPhone),
                      icon: Icons.phone_outlined,
                    ),
                    LabelValue(
                      label: 'Assignée à',
                      value: emptyDash(order.assignedTo),
                      icon: Icons.badge_outlined,
                    ),
                    LabelValue(
                      label: 'Quantité totale',
                      value: '${order.totalQuantity} unité(s)',
                      icon: Icons.numbers_rounded,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const SectionTitle(
                  title: 'Détail des travaux',
                  subtitle: 'Prestations, quantités et prix',
                ),
                const SizedBox(height: 8),
                for (final line in order.lines)
                  _DetailLine(
                    description: line.description,
                    quantity: line.quantity,
                    unitPrice: line.unitPrice,
                  ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    SizedBox(
                      width: 280,
                      child: Column(
                        children: [
                          _TotalLine(
                            label: 'Sous-total',
                            value: order.subtotal,
                            settings: store.settings,
                          ),
                          if (order.discount > 0)
                            _TotalLine(
                              label: 'Remise',
                              value: -order.discount,
                              settings: store.settings,
                            ),
                          const Divider(height: 16),
                          _TotalLine(
                            label: 'Total',
                            value: order.total,
                            settings: store.settings,
                            bold: true,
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
                if (order.notes.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  LabelValue(
                    label: 'Instructions',
                    value: order.notes,
                    icon: Icons.notes_rounded,
                    maxLines: 6,
                  ),
                ],
                if (payments.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const SectionTitle(
                    title: 'Paiements',
                    subtitle: 'Encaissements rattachés à cette commande',
                  ),
                  const SizedBox(height: 6),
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

class _OrderRow extends StatelessWidget {
  const _OrderRow({
    required this.order,
    required this.onDetails,
    required this.onEdit,
    required this.onStatus,
    required this.onPay,
    required this.onPdf,
    required this.onDelete,
  });

  final Order order;
  final VoidCallback onDetails;
  final VoidCallback onEdit;
  final VoidCallback onStatus;
  final VoidCallback onPay;
  final VoidCallback onPdf;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final theme = Theme.of(context);
    final paid = store.paidFor(PaymentSource.commande, order.id);
    final balance = (order.total - paid).clamp(0, double.infinity).toDouble();
    final wide = MediaQuery.sizeOf(context).width >= 760;
    final late =
        order.isOpen && order.dueDate != null && daysUntil(order.dueDate) < 0;

    return InkWell(
      borderRadius: BorderRadius.circular(15),
      onTap: onDetails,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: orderStatusColor(order.status).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.print_rounded,
                color: orderStatusColor(order.status),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${order.number} • ${order.clientName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (order.priority != OrderPriority.normale) ...[
                        const SizedBox(width: 6),
                        Icon(
                          Icons.flag_rounded,
                          size: 14,
                          color: orderPriorityColor(order.priority),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    order.lines.isEmpty
                        ? 'Aucune ligne'
                        : '${order.lines.first.description}'
                              '${order.lines.length > 1 ? ' +${order.lines.length - 1} autre(s)' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      StatusChip(
                        label: order.status.label,
                        color: orderStatusColor(order.status),
                        dense: true,
                      ),
                      if (order.dueDate != null)
                        StatusChip(
                          label: late
                              ? 'Retard ${-daysUntil(order.dueDate)} j'
                              : 'Livraison ${formatDate(order.dueDate)}',
                          color: late ? AppColors.rose : AppColors.teal,
                          dense: true,
                        ),
                      if (order.assignedTo.trim().isNotEmpty)
                        StatusChip(
                          label: order.assignedTo,
                          color: AppColors.violet,
                          dense: true,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (wide)
              SizedBox(
                width: 132,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    MoneyText(
                      order.total,
                      compact: true,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      balance <= 0
                          ? 'Payé'
                          : 'Solde ${formatMoney(balance, symbol: store.settings.currencySymbol, decimals: store.settings.currency == 'USD' ? 2 : 0)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: balance <= 0 ? AppColors.green : AppColors.rose,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            PopupMenuButton<String>(
              tooltip: 'Actions',
              onSelected: (value) {
                switch (value) {
                  case 'details':
                    onDetails();
                  case 'edit':
                    onEdit();
                  case 'status':
                    onStatus();
                  case 'pay':
                    onPay();
                  case 'pdf':
                    onPdf();
                  case 'delete':
                    onDelete();
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'details',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.visibility_outlined, size: 18),
                    title: Text('Voir le détail'),
                  ),
                ),
                PopupMenuItem(
                  value: 'edit',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.edit_outlined, size: 18),
                    title: Text('Modifier'),
                  ),
                ),
                PopupMenuItem(
                  value: 'status',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.swap_horiz_rounded, size: 18),
                    title: Text('Changer le statut'),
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
                PopupMenuItem(
                  value: 'pdf',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.picture_as_pdf_outlined, size: 18),
                    title: Text('Bon de commande PDF'),
                  ),
                ),
                PopupMenuDivider(),
                PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: AppColors.rose,
                    ),
                    title: Text(
                      'Supprimer',
                      style: TextStyle(color: AppColors.rose),
                    ),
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

class _DetailLine extends StatelessWidget {
  const _DetailLine({
    required this.description,
    required this.quantity,
    required this.unitPrice,
  });

  final String description;
  final int quantity;
  final double unitPrice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              description,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 46,
            child: Text(
              '× $quantity',
              textAlign: TextAlign.right,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 100,
            child: Text(
              formatMoney(
                unitPrice,
                symbol: context.watch<AppStore>().settings.currencySymbol,
                decimals: context.watch<AppStore>().settings.currency == 'USD'
                    ? 2
                    : 0,
              ),
              textAlign: TextAlign.right,
              style: theme.textTheme.bodySmall,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 108,
            child: Text(
              formatMoney(
                quantity * unitPrice,
                symbol: context.watch<AppStore>().settings.currencySymbol,
                decimals: context.watch<AppStore>().settings.currency == 'USD'
                    ? 2
                    : 0,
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
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(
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

class _OrderLineDraft {
  _OrderLineDraft({
    this.service,
    String description = '',
    String quantity = '1',
    String price = '',
  }) : description = TextEditingController(text: description),
       quantity = TextEditingController(text: quantity),
       price = TextEditingController(text: price);

  ServiceItem? service;
  TextEditingController description;
  TextEditingController quantity;
  TextEditingController price;

  void dispose() {
    description.dispose();
    quantity.dispose();
    price.dispose();
  }
}

class _OrderFormDialog extends StatefulWidget {
  const _OrderFormDialog({this.order});

  final Order? order;

  @override
  State<_OrderFormDialog> createState() => _OrderFormDialogState();
}

class _OrderFormDialogState extends State<_OrderFormDialog> {
  late final TextEditingController _clientName;
  late final TextEditingController _clientPhone;
  late final TextEditingController _assignedTo;
  late final TextEditingController _notes;
  late final TextEditingController _discount;
  final List<_OrderLineDraft> _lines = [];
  String? _clientId;
  OrderPriority _priority = OrderPriority.normale;
  OrderStatus _status = OrderStatus.enAttente;
  DateTime? _dueDate;
  String? _error;

  @override
  void initState() {
    super.initState();
    final order = widget.order;
    _clientName = TextEditingController(text: order?.clientName ?? '');
    _clientPhone = TextEditingController(text: order?.clientPhone ?? '');
    _assignedTo = TextEditingController(text: order?.assignedTo ?? '');
    _notes = TextEditingController(text: order?.notes ?? '');
    _discount = TextEditingController(
      text: order == null || order.discount == 0
          ? ''
          : order.discount.toStringAsFixed(0),
    );
    _clientId = order?.clientId;
    _priority = order?.priority ?? OrderPriority.normale;
    _status = order?.status ?? OrderStatus.enAttente;
    _dueDate = order?.dueDate;
    if (order != null) {
      for (final line in order.lines) {
        ServiceItem? service;
        if (line.serviceId != null) {
          for (final item in context.read<AppStore>().services) {
            if (item.id == line.serviceId) {
              service = item;
              break;
            }
          }
        }
        _lines.add(
          _OrderLineDraft(
            service: service,
            description: line.description,
            quantity: '${line.quantity}',
            price: line.priceText,
          ),
        );
      }
    }
    if (_lines.isEmpty) _lines.add(_OrderLineDraft());
  }

  @override
  void dispose() {
    _clientName.dispose();
    _clientPhone.dispose();
    _assignedTo.dispose();
    _notes.dispose();
    _discount.dispose();
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  double get _subtotal {
    var total = 0.0;
    for (final line in _lines) {
      final quantity = parseIntValue(line.quantity.text) ?? 0;
      final price = parseAmount(line.price.text) ?? 0;
      total += quantity * price;
    }
    return total;
  }

  void _selectService(_OrderLineDraft draft, String? serviceId) {
    ServiceItem? selected;
    for (final service in context.read<AppStore>().services) {
      if (service.id == serviceId) {
        selected = service;
        break;
      }
    }
    setState(() {
      draft.service = selected;
      if (selected != null) {
        draft.description.text = selected.name;
        draft.price.text = selected.price.toStringAsFixed(0);
      }
    });
  }

  void _save() {
    final store = context.read<AppStore>();
    final lines = <OrderLine>[];
    for (final draft in _lines) {
      final description = draft.description.text.trim();
      final rawQuantity = draft.quantity.text.trim();
      final rawPrice = draft.price.text.trim();
      if (description.isEmpty && rawQuantity.isEmpty && rawPrice.isEmpty) {
        continue;
      }
      if (description.isEmpty) {
        setState(() => _error = 'Chaque ligne doit avoir une description.');
        return;
      }
      final quantity = parseIntValue(rawQuantity);
      if (quantity == null || quantity <= 0) {
        setState(() => _error = 'Quantité invalide pour « $description ».');
        return;
      }
      final price = parseAmount(rawPrice);
      if (price == null || price < 0) {
        setState(() => _error = 'Prix invalide pour « $description ».');
        return;
      }
      lines.add(
        OrderLine(
          serviceId: draft.service?.id,
          description: description,
          quantity: quantity,
          unitPrice: price,
        ),
      );
    }
    if (lines.isEmpty) {
      setState(() => _error = 'Ajoutez au moins une ligne de prestation.');
      return;
    }
    final discount = parseAmount(_discount.text) ?? 0;
    final clientName = _clientName.text.trim().isEmpty
        ? 'Client de passage'
        : _clientName.text.trim();
    try {
      if (widget.order == null) {
        store.createOrder(
          clientId: _clientId,
          clientName: clientName,
          clientPhone: _clientPhone.text,
          lines: lines,
          status: _status,
          priority: _priority,
          assignedTo: _assignedTo.text,
          dueDate: _dueDate,
          notes: _notes.text,
          discount: discount,
        );
      } else {
        final existing = widget.order!;
        store.updateOrder(
          Order(
            id: existing.id,
            number: existing.number,
            clientId: _clientId,
            clientName: clientName,
            clientPhone: _clientPhone.text.trim(),
            lines: lines,
            status: _status,
            priority: _priority,
            assignedTo: _assignedTo.text.trim(),
            dueDate: _dueDate,
            notes: _notes.text.trim(),
            createdAt: existing.createdAt,
            updatedAt: DateTime.now(),
            discount: discount,
          ),
        );
      }
      Navigator.of(context).pop(true);
    } on StateError catch (error) {
      setState(() => _error = error.message);
    } catch (error) {
      setState(() => _error = 'Enregistrement impossible : $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final settings = store.settings;
    final total = (_subtotal - (parseAmount(_discount.text) ?? 0))
        .clamp(0, double.infinity)
        .toDouble();

    return AppDialog(
      title: widget.order == null
          ? 'Nouvelle commande'
          : 'Modifier la commande',
      subtitle: widget.order == null
          ? 'Sélectionnez les prestations, la priorité et l’échéance.'
          : 'Mise à jour de ${widget.order!.number}',
      maxWidth: 940,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Annuler'),
        ),
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.save_rounded, size: 18),
          label: const Text('Enregistrer'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle(
            title: 'Client & suivi',
            subtitle: 'Coordonnées et affectation du travail',
          ),
          const SizedBox(height: 12),
          FormGrid(
            children: [
              AppDropdown<String?>(
                label: 'Client enregistré',
                icon: Icons.people_alt_outlined,
                value: _clientId,
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Client de passage / saisie libre'),
                  ),
                  for (final client in store.sortedClients)
                    DropdownMenuItem<String?>(
                      value: client.id,
                      child: Text(client.name),
                    ),
                ],
                onChanged: (value) {
                  setState(() {
                    _clientId = value;
                    if (value != null) {
                      final client = store.clientById(value);
                      if (client != null) {
                        _clientName.text = client.name;
                        _clientPhone.text = client.phone;
                      }
                    }
                  });
                },
              ),
              TextField(
                controller: _clientName,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nom du client',
                  prefixIcon: Icon(Icons.person_outline_rounded, size: 19),
                ),
              ),
              TextField(
                controller: _clientPhone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Téléphone',
                  prefixIcon: Icon(Icons.phone_outlined, size: 19),
                ),
              ),
              TextField(
                controller: _assignedTo,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Assignée à',
                  prefixIcon: Icon(Icons.badge_outlined, size: 19),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FormGrid(
            children: [
              AppDropdown<OrderPriority>(
                label: 'Priorité',
                icon: Icons.flag_outlined,
                value: _priority,
                items: [
                  for (final priority in OrderPriority.values)
                    DropdownMenuItem(
                      value: priority,
                      child: Text(priority.label),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _priority = value);
                },
              ),
              AppDropdown<OrderStatus>(
                label: 'Statut',
                icon: Icons.swap_horiz_rounded,
                value: _status,
                items: [
                  for (final status in OrderStatus.values)
                    DropdownMenuItem(value: status, child: Text(status.label)),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _status = value);
                },
              ),
              AppDateField(
                label: 'Date de livraison',
                value: _dueDate,
                onChanged: (value) => setState(() => _dueDate = value),
              ),
              TextField(
                controller: _discount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Remise',
                  prefixIcon: const Icon(Icons.percent_rounded, size: 19),
                  suffixText: settings.currencySymbol,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Expanded(
                child: SectionTitle(
                  title: 'Prestations',
                  subtitle: 'Description, quantité et prix unitaire',
                ),
              ),
              TextButton.icon(
                onPressed: () => setState(() => _lines.add(_OrderLineDraft())),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Ajouter'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var index = 0; index < _lines.length; index++)
            _OrderLineEditor(
              key: ObjectKey(_lines[index]),
              draft: _lines[index],
              services: store.sortedServices
                  .where((item) => item.active)
                  .toList(),
              onServiceChanged: (value) => _selectService(_lines[index], value),
              onChanged: () => setState(() {}),
              onRemove: _lines.length <= 1
                  ? null
                  : () {
                      final draft = _lines.removeAt(index);
                      draft.dispose();
                      setState(() {});
                    },
            ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _notes,
                  maxLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Instructions / notes',
                    prefixIcon: Icon(Icons.notes_rounded, size: 19),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              SizedBox(
                width: 220,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Sous-total : ${formatMoney(_subtotal, symbol: settings.currencySymbol)}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      'Total : ${formatMoney(total, symbol: settings.currencySymbol)}',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                    SecondaryMoney(total, compact: true),
                  ],
                ),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            InfoBanner(
              message: _error!,
              color: Theme.of(context).colorScheme.error,
              icon: Icons.error_outline_rounded,
            ),
          ],
        ],
      ),
    );
  }
}

class _OrderLineEditor extends StatelessWidget {
  const _OrderLineEditor({
    super.key,
    required this.draft,
    required this.services,
    required this.onServiceChanged,
    required this.onChanged,
    this.onRemove,
  });

  final _OrderLineDraft draft;
  final List<ServiceItem> services;
  final ValueChanged<String?> onServiceChanged;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final settings = store.settings;
    final quantity = parseIntValue(draft.quantity.text) ?? 0;
    final price = parseAmount(draft.price.text) ?? 0;
    final lineTotal = quantity * price;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: Theme.of(
            context,
          ).colorScheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: AppDropdown<String?>(
                  label: 'Prestation du catalogue',
                  icon: Icons.inventory_2_outlined,
                  value: draft.service?.id,
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Ligne libre'),
                    ),
                    for (final service in services)
                      DropdownMenuItem<String?>(
                        value: service.id,
                        child: Text(
                          '${service.name} — ${formatMoney(service.price, symbol: settings.currencySymbol)}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: onServiceChanged,
                ),
              ),
              if (onRemove != null) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Retirer la ligne',
                  onPressed: onRemove,
                  icon: const Icon(Icons.delete_outline_rounded, size: 19),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 4,
                child: TextField(
                  controller: draft.description,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    isDense: true,
                  ),
                  onChanged: (_) => onChanged(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 1,
                child: TextField(
                  controller: draft.quantity,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Qté',
                    isDense: true,
                  ),
                  onChanged: (_) => onChanged(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: draft.price,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Prix unit.',
                    isDense: true,
                    suffixText: settings.currencySymbol,
                  ),
                  onChanged: (_) => onChanged(),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 104,
                height: 48,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatMoney(
                        lineTotal,
                        symbol: settings.currencySymbol,
                        decimals: settings.currency == 'USD' ? 2 : 0,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Total ligne',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 8.5,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

extension on OrderLine {
  String get priceText => unitPrice.toStringAsFixed(0);
}
