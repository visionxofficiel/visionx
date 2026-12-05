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

class CashPage extends StatefulWidget {
  const CashPage({super.key});

  @override
  State<CashPage> createState() => _CashPageState();
}

class _CashPageState extends State<CashPage> {
  int _period = 0;
  PaymentMethod? _method;
  PaymentSource? _source;

  DateTime get _start {
    final now = DateTime.now();
    return switch (_period) {
      0 => startOfDay(now),
      1 => startOfDay(now.subtract(const Duration(days: 6))),
      2 => startOfDay(now.subtract(const Duration(days: 29))),
      _ => DateTime(2000),
    };
  }

  String get _periodLabel => switch (_period) {
    0 => 'Aujourd’hui',
    1 => '7 derniers jours',
    2 => '30 derniers jours',
    _ => 'Tout l’historique',
  };

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final settings = store.settings;
    final now = DateTime.now();
    final payments =
        store
            .paymentsBetween(_start, now)
            .where(
              (payment) =>
                  (_method == null || payment.method == _method) &&
                  (_source == null || payment.sourceType == _source),
            )
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    final expenses = store.expensesBetween(_start, now).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final todayPayments = store.paymentsBetween(now, now);
    final todayExpenses = store.expensesBetween(now, now);
    final methodTotals = store.methodTotalsOn(now);
    final cashIn = store.cashInOn(now);
    final cashOut = store.expensesOn(now);
    final opening = store.suggestedOpeningFloat;
    final theoretical = opening + cashIn - cashOut;
    CashClosure? todayClosure;
    for (final closure in store.closures) {
      if (isSameDay(closure.date, now)) {
        todayClosure = closure;
        break;
      }
    }
    final difference = todayClosure?.difference;

    String money(double value) => formatMoney(
      value,
      symbol: settings.currencySymbol,
      decimals: settings.currency == 'USD' ? 2 : 0,
    );

    return AppPage(
      children: [
        PageHeader(
          title: 'Caisse & dépenses',
          subtitle:
              'Suivez les encaissements, justifiez les sorties et clôturez la caisse en toute transparence.',
          actions: [
            OutlinedButton.icon(
              onPressed: () => _printReport(context, now),
              icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
              label: const Text('Rapport de caisse'),
            ),
            FilledButton.icon(
              onPressed: () => _openClosure(context),
              icon: const Icon(Icons.lock_clock_rounded, size: 18),
              label: const Text('Clôturer la caisse'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 220,
          children: [
            StatCard(
              label: 'Fond de caisse',
              value: money(opening),
              icon: Icons.account_balance_wallet_rounded,
              color: AppColors.primary,
              caption: 'Repris de la dernière clôture',
            ),
            StatCard(
              label: 'Entrées espèces',
              value: money(cashIn),
              icon: Icons.south_west_rounded,
              color: AppColors.green,
              caption: '${todayPayments.length} encaissement(s) ce jour',
            ),
            StatCard(
              label: 'Dépenses du jour',
              value: money(cashOut),
              icon: Icons.north_east_rounded,
              color: AppColors.rose,
              caption: '${todayExpenses.length} sortie(s) justifiée(s)',
            ),
            StatCard(
              label: todayClosure == null
                  ? 'Caisse théorique'
                  : 'Écart de caisse',
              value: todayClosure == null
                  ? money(theoretical)
                  : difference == null
                  ? '—'
                  : money(difference),
              icon: todayClosure == null
                  ? Icons.calculate_rounded
                  : Icons.fact_check_rounded,
              color: todayClosure == null
                  ? AppColors.violet
                  : (difference ?? 0) == 0
                  ? AppColors.green
                  : AppColors.amber,
              caption: todayClosure == null
                  ? 'Non encore clôturée'
                  : 'Caisse clôturée par ${todayClosure.closedBy}',
            ),
          ],
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 160,
          spacing: 10,
          children: [
            for (final entry in methodTotals.entries)
              _MethodCard(
                method: entry.key,
                amount: entry.value,
                money: money(entry.value),
              ),
          ],
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(
                title: 'Encaissements',
                subtitle: '${payments.length} paiement(s) • $_periodLabel',
                action: Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _openDiversPayment(context),
                      icon: const Icon(Icons.add_card_rounded, size: 17),
                      label: const Text('Encaisser'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (var index = 0; index < 4; index++)
                    ChoiceChip(
                      label: Text(switch (index) {
                        0 => 'Aujourd’hui',
                        1 => '7 jours',
                        2 => '30 jours',
                        _ => 'Tout',
                      }),
                      selected: _period == index,
                      onSelected: (_) => setState(() => _period = index),
                    ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 200,
                    child: AppDropdown<PaymentMethod?>(
                      label: 'Moyen',
                      icon: Icons.credit_card_rounded,
                      value: _method,
                      items: [
                        const DropdownMenuItem<PaymentMethod?>(
                          value: null,
                          child: Text('Tous les moyens'),
                        ),
                        for (final method in PaymentMethod.values)
                          DropdownMenuItem<PaymentMethod?>(
                            value: method,
                            child: Text(method.label),
                          ),
                      ],
                      onChanged: (value) => setState(() => _method = value),
                    ),
                  ),
                  SizedBox(
                    width: 220,
                    child: AppDropdown<PaymentSource?>(
                      label: 'Activité',
                      icon: Icons.category_outlined,
                      value: _source,
                      items: [
                        const DropdownMenuItem<PaymentSource?>(
                          value: null,
                          child: Text('Toutes les activités'),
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
                ],
              ),
              const SizedBox(height: 12),
              if (payments.isEmpty)
                const EmptyState(
                  icon: Icons.receipt_outlined,
                  title: 'Aucun encaissement',
                  message:
                      'Les paiements enregistrés apparaîtront ici avec leur reçu.',
                )
              else
                for (final payment in payments.take(150))
                  _PaymentRow(
                    payment: payment,
                    onPdf: () => _printReceipt(context, payment),
                    onDelete: () => _deletePayment(context, payment),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(
                title: 'Dépenses',
                subtitle:
                    '${expenses.length} dépense(s) • ${money(expenses.fold<double>(0, (sum, item) => sum + item.amount))}',
                action: OutlinedButton.icon(
                  onPressed: () => _openExpenseForm(context),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('Nouvelle dépense'),
                ),
              ),
              const SizedBox(height: 10),
              if (expenses.isEmpty)
                const EmptyState(
                  icon: Icons.money_off_csred_outlined,
                  title: 'Aucune dépense',
                  message:
                      'Enregistrez les achats et charges pour calculer le bénéfice réel.',
                )
              else
                for (final expense in expenses.take(120))
                  _ExpenseRow(
                    expense: expense,
                    onEdit: () => _openExpenseForm(context, expense: expense),
                    onDelete: () => _deleteExpense(context, expense),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionTitle(
                title: 'Historique des clôtures',
                subtitle: 'Écarts constatés et responsables',
              ),
              const SizedBox(height: 10),
              if (store.closures.isEmpty)
                const EmptyState(
                  icon: Icons.lock_clock_outlined,
                  title: 'Aucune clôture',
                  message:
                      'Clôturez la caisse en fin de journée pour figer les comptes.',
                )
              else
                for (final closure in store.closures.take(30))
                  _ClosureRow(
                    closure: closure,
                    onPdf: () => _printReport(context, closure.date),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openDiversPayment(BuildContext context) async {
    final payment = await showPaymentDialog(
      context,
      sourceType: PaymentSource.divers,
      label: 'Encaissement divers',
      balance: 0,
      freeAmount: true,
    );
    if (!context.mounted || payment == null) return;
    showPaymentRecorded(context, payment);
  }

  Future<void> _openClosure(BuildContext context) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => const _ClosureDialog(),
    );
    if (!context.mounted || saved != true) return;
    showAppSnack(
      context,
      'Caisse clôturée. Le rapport peut être imprimé depuis l’historique.',
    );
  }

  Future<void> _openExpenseForm(
    BuildContext context, {
    Expense? expense,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ExpenseFormDialog(expense: expense),
    );
    if (!context.mounted || saved != true) return;
    showAppSnack(
      context,
      expense == null ? 'Dépense enregistrée.' : 'Dépense mise à jour.',
    );
  }

  Future<void> _deleteExpense(BuildContext context, Expense expense) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer la dépense',
      message:
          'Supprimer « ${expense.label} » de ${formatMoney(expense.amount, symbol: context.read<AppStore>().settings.currencySymbol)} ?',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    context.read<AppStore>().deleteExpense(expense.id);
    showAppSnack(context, 'Dépense supprimée.');
  }

  Future<void> _deletePayment(BuildContext context, Payment payment) async {
    final reason = await showReasonDialog(
      context,
      title: 'Supprimer l’encaissement ${payment.number}',
      message:
          'Le paiement sera retiré de la caisse et le solde de l’activité sera recalculé. Cette opération est réservée aux corrections et reste tracée dans le journal.',
      confirmLabel: 'Supprimer',
      hint: 'Motif de la correction',
    );
    if (reason == null || !context.mounted) return;
    context.read<AppStore>().deletePayment(payment.id, reason: reason);
    if (!context.mounted) return;
    showAppSnack(context, 'Encaissement supprimé.');
  }

  Future<void> _printReceipt(BuildContext context, Payment payment) async {
    final store = context.read<AppStore>();
    try {
      await PdfService.printReceipt(payment: payment, settings: store.settings);
    } catch (error) {
      if (context.mounted) {
        showAppSnack(context, 'PDF impossible : $error', error: true);
      }
    }
  }

  Future<void> _printReport(BuildContext context, DateTime date) async {
    final store = context.read<AppStore>();
    try {
      await PdfService.printCashReport(store: store, date: date);
    } catch (error) {
      if (context.mounted) {
        showAppSnack(context, 'PDF impossible : $error', error: true);
      }
    }
  }
}

class _MethodCard extends StatelessWidget {
  const _MethodCard({
    required this.method,
    required this.amount,
    required this.money,
  });

  final PaymentMethod method;
  final double amount;
  final String money;

  @override
  Widget build(BuildContext context) {
    final color = amount > 0 ? paymentMethodColor(method) : AppColors.teal;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: [
          Icon(_iconFor(method), size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  method.label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 9.5,
                  ),
                ),
                Text(
                  money,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w800,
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

IconData _iconFor(PaymentMethod method) => switch (method) {
  PaymentMethod.especes => Icons.payments_rounded,
  PaymentMethod.mobileMoney => Icons.phone_android_rounded,
  PaymentMethod.banque => Icons.account_balance_rounded,
  PaymentMethod.carte => Icons.credit_card_rounded,
};

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({
    required this.payment,
    required this.onPdf,
    required this.onDelete,
  });

  final Payment payment;
  final VoidCallback onPdf;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final theme = Theme.of(context);
    final settings = store.settings;
    final color = paymentMethodColor(payment.method);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(_iconFor(payment.method), size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${payment.number} • ${payment.clientName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${formatDateTime(payment.date)} • ${payment.sourceType.label} • ${payment.method.label}'
                  '${payment.label.trim().isEmpty ? '' : ' • ${payment.label}'}',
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
          Text(
            formatMoney(
              payment.amount,
              symbol: settings.currencySymbol,
              decimals: settings.currency == 'USD' ? 2 : 0,
            ),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.green,
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Actions',
            onSelected: (value) {
              switch (value) {
                case 'pdf':
                  onPdf();
                case 'delete':
                  onDelete();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'pdf',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.picture_as_pdf_outlined, size: 18),
                  title: Text('Reçu PDF'),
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
                    'Corriger / supprimer',
                    style: TextStyle(color: AppColors.rose),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ExpenseRow extends StatelessWidget {
  const _ExpenseRow({
    required this.expense,
    required this.onEdit,
    required this.onDelete,
  });

  final Expense expense;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final theme = Theme.of(context);
    final settings = store.settings;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.rose.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.receipt_long_rounded,
              size: 18,
              color: AppColors.rose,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  expense.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${formatDate(expense.date)} • ${expense.category.label} • ${expense.paidBy}'
                  '${expense.note.trim().isEmpty ? '' : ' • ${expense.note}'}',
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
          Text(
            formatMoney(
              expense.amount,
              symbol: settings.currencySymbol,
              decimals: settings.currency == 'USD' ? 2 : 0,
            ),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.rose,
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Actions',
            onSelected: (value) {
              switch (value) {
                case 'edit':
                  onEdit();
                case 'delete':
                  onDelete();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'edit',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.edit_outlined, size: 18),
                  title: Text('Modifier'),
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
    );
  }
}

class _ClosureRow extends StatelessWidget {
  const _ClosureRow({required this.closure, required this.onPdf});

  final CashClosure closure;
  final VoidCallback onPdf;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final theme = Theme.of(context);
    final settings = store.settings;
    final color = closure.difference == 0
        ? AppColors.green
        : closure.difference > 0
        ? AppColors.amber
        : AppColors.rose;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.lock_clock_rounded, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formatLongDate(closure.date),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Fond ${formatMoney(closure.openingFloat, symbol: settings.currencySymbol)} • '
                  'Entrées ${formatMoney(closure.cashIn, symbol: settings.currencySymbol)} • '
                  'Sorties ${formatMoney(closure.cashOut, symbol: settings.currencySymbol)}',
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
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Écart ${formatMoney(closure.difference, symbol: settings.currencySymbol)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              Text(
                closure.closedBy,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: 9,
                ),
              ),
            ],
          ),
          IconButton(
            tooltip: 'Rapport PDF',
            onPressed: onPdf,
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
          ),
        ],
      ),
    );
  }
}

class _ClosureDialog extends StatefulWidget {
  const _ClosureDialog();

  @override
  State<_ClosureDialog> createState() => _ClosureDialogState();
}

class _ClosureDialogState extends State<_ClosureDialog> {
  late final TextEditingController _opening;
  late final TextEditingController _counted;
  final _note = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    final store = context.read<AppStore>();
    _opening = TextEditingController(
      text: store.suggestedOpeningFloat.toStringAsFixed(0),
    );
    _counted = TextEditingController(
      text: store.todayTheoreticalCash.toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _opening.dispose();
    _counted.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final store = context.read<AppStore>();
    final opening = parseAmount(_opening.text);
    final counted = parseAmount(_counted.text);
    if (opening == null || opening < 0) {
      setState(() => _error = 'Indiquez un fond de caisse valide.');
      return;
    }
    if (counted == null || counted < 0) {
      setState(() => _error = 'Indiquez le montant réellement compté.');
      return;
    }
    try {
      store.createCashClosure(
        openingFloat: opening,
        counted: counted,
        note: _note.text,
      );
      Navigator.of(context).pop(true);
    } on StateError catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final settings = store.settings;
    final opening = parseAmount(_opening.text) ?? 0;
    final counted = parseAmount(_counted.text) ?? 0;
    final theoretical =
        opening +
        store.cashInOn(DateTime.now()) -
        store.expensesOn(DateTime.now());
    final difference = counted - theoretical;

    String money(double value) => formatMoney(
      value,
      symbol: settings.currencySymbol,
      decimals: settings.currency == 'USD' ? 2 : 0,
    );

    return AppDialog(
      title: 'Clôturer la caisse',
      subtitle: formatLongDate(DateTime.now()),
      maxWidth: 620,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Annuler'),
        ),
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.lock_rounded, size: 18),
          label: const Text('Clôturer'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InfoBanner(
            message:
                'Entrées espèces du jour : ${money(store.cashInOn(DateTime.now()))} • '
                'Dépenses : ${money(store.expensesOn(DateTime.now()))}',
            icon: Icons.info_outline_rounded,
          ),
          const SizedBox(height: 14),
          FormGrid(
            children: [
              TextField(
                controller: _opening,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Fond de caisse',
                  prefixIcon: const Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 19,
                  ),
                  suffixText: settings.currencySymbol,
                ),
                onChanged: (_) => setState(() {}),
              ),
              TextField(
                controller: _counted,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Montant compté *',
                  prefixIcon: const Icon(Icons.calculate_outlined, size: 19),
                  suffixText: settings.currencySymbol,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.055),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.15),
              ),
            ),
            child: Column(
              children: [
                _Line(label: 'Théorique', value: money(theoretical)),
                _Line(label: 'Compté', value: money(counted)),
                const Divider(height: 14),
                _Line(
                  label: 'Écart',
                  value: money(difference),
                  bold: true,
                  color: difference == 0
                      ? AppColors.green
                      : difference > 0
                      ? AppColors.amber
                      : AppColors.rose,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _note,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Note de clôture',
              prefixIcon: Icon(Icons.notes_rounded, size: 19),
            ),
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

class _Line extends StatelessWidget {
  const _Line({
    required this.label,
    required this.value,
    this.bold = false,
    this.color,
  });

  final String label;
  final String value;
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
            value,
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

class _ExpenseFormDialog extends StatefulWidget {
  const _ExpenseFormDialog({this.expense});

  final Expense? expense;

  @override
  State<_ExpenseFormDialog> createState() => _ExpenseFormDialogState();
}

class _ExpenseFormDialogState extends State<_ExpenseFormDialog> {
  late final TextEditingController _label;
  late final TextEditingController _amount;
  late final TextEditingController _note;
  late ExpenseCategory _category;
  DateTime _date = DateTime.now();
  String? _error;

  @override
  void initState() {
    super.initState();
    final expense = widget.expense;
    _label = TextEditingController(text: expense?.label ?? '');
    _amount = TextEditingController(
      text: expense == null ? '' : expense.amount.toStringAsFixed(0),
    );
    _note = TextEditingController(text: expense?.note ?? '');
    _category = expense?.category ?? ExpenseCategory.fournitures;
    _date = expense?.date ?? DateTime.now();
  }

  @override
  void dispose() {
    _label.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final store = context.read<AppStore>();
    final amount = parseAmount(_amount.text);
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Indiquez un montant supérieur à zéro.');
      return;
    }
    try {
      if (widget.expense == null) {
        store.addExpense(
          label: _label.text,
          category: _category,
          amount: amount,
          date: _date,
          note: _note.text,
        );
      } else {
        final existing = widget.expense!;
        store.updateExpense(
          Expense(
            id: existing.id,
            label: _label.text.trim(),
            category: _category,
            amount: amount,
            date: _date,
            paidBy: existing.paidBy,
            note: _note.text.trim(),
          ),
        );
      }
      Navigator.of(context).pop(true);
    } on StateError catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppStore>().settings;
    return AppDialog(
      title: widget.expense == null
          ? 'Nouvelle dépense'
          : 'Modifier la dépense',
      subtitle: 'Toute sortie doit être justifiée et traçable.',
      maxWidth: 600,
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
          TextField(
            controller: _label,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Libellé *',
              prefixIcon: Icon(Icons.receipt_long_outlined, size: 19),
            ),
          ),
          const SizedBox(height: 14),
          FormGrid(
            children: [
              AppDropdown<ExpenseCategory>(
                label: 'Catégorie',
                icon: Icons.category_outlined,
                value: _category,
                items: [
                  for (final category in ExpenseCategory.values)
                    DropdownMenuItem(
                      value: category,
                      child: Text(category.label),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _category = value);
                },
              ),
              TextField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Montant *',
                  prefixIcon: const Icon(Icons.payments_outlined, size: 19),
                  suffixText: settings.currencySymbol,
                ),
              ),
              AppDateField(
                label: 'Date de la dépense',
                value: _date,
                allowClear: false,
                onChanged: (value) {
                  if (value != null) setState(() => _date = value);
                },
              ),
              TextField(
                controller: _note,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Justification / note',
                  prefixIcon: Icon(Icons.notes_rounded, size: 19),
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
