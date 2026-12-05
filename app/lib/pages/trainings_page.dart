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

class TrainingsPage extends StatefulWidget {
  const TrainingsPage({super.key});

  @override
  State<TrainingsPage> createState() => _TrainingsPageState();
}

class _TrainingsPageState extends State<TrainingsPage> {
  final _search = TextEditingController();
  String _query = '';
  bool _showArchived = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Training> _filtered(AppStore store) {
    final query = _query.trim().toLowerCase();
    return store.sortedTrainings.where((training) {
      if (!_showArchived && !training.active) return false;
      if (query.isEmpty) return true;
      return training.title.toLowerCase().contains(query) ||
          training.trainer.toLowerCase().contains(query) ||
          training.level.toLowerCase().contains(query) ||
          training.category.label.toLowerCase().contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final trainings = _filtered(store);
    final active = store.trainings.where((training) => training.active).length;
    final seats = store.trainings.fold<int>(
      0,
      (sum, training) => sum + store.seatsLeft(training),
    );
    final collected = store.collectedTrainingFees;

    String money(double value) => formatMoney(
      value,
      symbol: store.settings.currencySymbol,
      decimals: store.settings.currency == 'USD' ? 2 : 0,
    );

    return AppPage(
      children: [
        PageHeader(
          title: 'Formations',
          subtitle:
              'Informatique, langues, bureautique et web : gérez les sessions, les apprenants et les frais.',
          actions: [
            FilledButton.icon(
              onPressed: () => _openTrainingForm(context),
              icon: const Icon(Icons.school_rounded, size: 18),
              label: const Text('Nouvelle formation'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 220,
          children: [
            StatCard(
              label: 'Formations actives',
              value: '$active',
              icon: Icons.school_rounded,
              color: AppColors.primary,
              caption: '${store.trainings.length} formation(s) au total',
            ),
            StatCard(
              label: 'Apprenants inscrits',
              value: '${store.enrollments.length}',
              icon: Icons.groups_rounded,
              color: AppColors.teal,
              caption: '$seats place(s) encore disponible(s)',
            ),
            StatCard(
              label: 'Frais encaissés',
              value: money(collected),
              icon: Icons.payments_rounded,
              color: AppColors.green,
              caption: 'Paiements liés aux inscriptions',
            ),
            StatCard(
              label: 'Reste à percevoir',
              value: money(
                store.enrollments.fold<double>(
                  0,
                  (sum, enrollment) =>
                      sum +
                      (enrollment.fee -
                              store.paidFor(
                                PaymentSource.formation,
                                enrollment.id,
                              ))
                          .clamp(0, double.infinity),
                ),
              ),
              icon: Icons.pending_actions_rounded,
              color: AppColors.rose,
              caption: 'Soldes des inscriptions',
            ),
          ],
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: AppSearchField(
                      controller: _search,
                      hint: 'Rechercher une formation, un formateur…',
                      onChanged: (value) => setState(() => _query = value),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilterChip(
                    label: const Text('Archives'),
                    selected: _showArchived,
                    onSelected: (value) =>
                        setState(() => _showArchived = value),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (trainings.isEmpty)
                const EmptyState(
                  icon: Icons.school_outlined,
                  title: 'Aucune formation',
                  message:
                      'Créez une session pour commencer à inscrire des apprenants.',
                )
              else
                ResponsiveGrid(
                  minItemWidth: 320,
                  spacing: 14,
                  children: [
                    for (final training in trainings)
                      _TrainingCard(
                        training: training,
                        onOpen: () => _openEnrollments(context, training),
                        onEdit: () =>
                            _openTrainingForm(context, training: training),
                        onToggle: () {
                          store.setTrainingActive(
                            training.id,
                            !training.active,
                          );
                          showAppSnack(
                            context,
                            training.active
                                ? 'Formation archivée.'
                                : 'Formation réactivée.',
                          );
                        },
                        onDelete: () => _deleteTraining(context, training),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openTrainingForm(
    BuildContext context, {
    Training? training,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _TrainingFormDialog(training: training),
    );
    if (!context.mounted || saved != true) return;
    showAppSnack(
      context,
      training == null ? 'Formation créée.' : 'Formation mise à jour.',
    );
  }

  Future<void> _deleteTraining(BuildContext context, Training training) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer la formation',
      message:
          'Supprimer « ${training.title} » ? La suppression est refusée si des apprenants y sont déjà inscrits.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final deleted = context.read<AppStore>().deleteTraining(training.id);
    if (!context.mounted) return;
    showAppSnack(
      context,
      deleted
          ? 'Formation supprimée.'
          : 'Suppression impossible : des inscriptions existent.',
      error: !deleted,
    );
  }

  void _openEnrollments(BuildContext context, Training training) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => _EnrollmentsDialog(training: training),
    );
  }
}

class _TrainingCard extends StatelessWidget {
  const _TrainingCard({
    required this.training,
    required this.onOpen,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
  });

  final Training training;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final theme = Theme.of(context);
    final settings = store.settings;
    final enrollments = store.enrollmentsFor(training.id);
    final paid = store.payments
        .where(
          (payment) =>
              payment.sourceType == PaymentSource.formation &&
              enrollments.any(
                (enrollment) => enrollment.id == payment.sourceId,
              ),
        )
        .fold<double>(0, (sum, payment) => sum + payment.amount);
    final seats = store.seatsLeft(training);
    final ratio = training.capacity <= 0
        ? 0.0
        : (enrollments.length / training.capacity).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: training.active
              ? theme.colorScheme.outlineVariant.withValues(alpha: 0.55)
              : AppColors.rose.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: (training.active ? AppColors.primary : AppColors.rose)
                      .withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _iconFor(training.category),
                  color: training.active ? AppColors.primary : AppColors.rose,
                  size: 20,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      training.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        training.category.label,
                        if (training.level.trim().isNotEmpty) training.level,
                        if (training.trainer.trim().isNotEmpty)
                          training.trainer,
                      ].join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Actions',
                onSelected: (value) {
                  switch (value) {
                    case 'open':
                      onOpen();
                    case 'edit':
                      onEdit();
                    case 'toggle':
                      onToggle();
                    case 'delete':
                      onDelete();
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'open',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.groups_outlined, size: 18),
                      title: Text('Gérer les inscriptions'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'edit',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.edit_outlined, size: 18),
                      title: Text('Modifier'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'toggle',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        training.active
                            ? Icons.archive_outlined
                            : Icons.unarchive_outlined,
                        size: 18,
                      ),
                      title: Text(training.active ? 'Archiver' : 'Réactiver'),
                    ),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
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
          if (training.description.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              training.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (!training.active)
                const StatusChip(
                  label: 'Archivée',
                  color: AppColors.rose,
                  dense: true,
                ),
              if (training.schedule.trim().isNotEmpty)
                StatusChip(
                  label: training.schedule,
                  color: AppColors.teal,
                  dense: true,
                  icon: Icons.schedule_rounded,
                ),
              if (training.startDate != null)
                StatusChip(
                  label: 'Début ${formatDate(training.startDate)}',
                  color: AppColors.violet,
                  dense: true,
                  icon: Icons.event_rounded,
                ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
              color: ratio >= 1 ? AppColors.rose : AppColors.primary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${enrollments.length}/${training.capacity} inscrit(s) • $seats place(s) restante(s)',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontSize: 9.5,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatMoney(
                        training.fee,
                        symbol: settings.currencySymbol,
                        decimals: settings.currency == 'USD' ? 2 : 0,
                      ),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                    Text(
                      'Encaissé : ${formatMoney(paid, symbol: settings.currencySymbol)}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.groups_rounded, size: 16),
                label: Text(
                  'Inscriptions (${enrollments.length})',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EnrollmentsDialog extends StatelessWidget {
  const _EnrollmentsDialog({required this.training});

  final Training training;

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: training.title,
      subtitle:
          '${training.category.label} • ${formatMoney(training.fee, symbol: context.watch<AppStore>().settings.currencySymbol)}',
      maxWidth: 900,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Fermer'),
        ),
        FilledButton.icon(
          onPressed: () => _addEnrollment(context),
          icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
          label: const Text('Inscrire un apprenant'),
        ),
      ],
      child: Consumer<AppStore>(
        builder: (context, store, _) {
          final enrollments = store.sortedEnrollments
              .where((item) => item.trainingId == training.id)
              .toList();
          final collected = enrollments.fold<double>(
            0,
            (sum, enrollment) =>
                sum + store.paidFor(PaymentSource.formation, enrollment.id),
          );
          final expected = enrollments.fold<double>(
            0,
            (sum, enrollment) => sum + enrollment.fee,
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ResponsiveGrid(
                minItemWidth: 150,
                spacing: 10,
                children: [
                  _MiniStat(
                    label: 'Inscrits',
                    value: '${enrollments.length}/${training.capacity}',
                    color: AppColors.primary,
                  ),
                  _MiniStat(
                    label: 'Attendu',
                    value: formatMoney(
                      expected,
                      symbol: store.settings.currencySymbol,
                    ),
                    color: AppColors.violet,
                  ),
                  _MiniStat(
                    label: 'Encaissé',
                    value: formatMoney(
                      collected,
                      symbol: store.settings.currencySymbol,
                    ),
                    color: AppColors.green,
                  ),
                  _MiniStat(
                    label: 'Solde',
                    value: formatMoney(
                      (expected - collected).clamp(0, double.infinity),
                      symbol: store.settings.currencySymbol,
                    ),
                    color: AppColors.rose,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (enrollments.isEmpty)
                const EmptyState(
                  icon: Icons.groups_outlined,
                  title: 'Aucun apprenant',
                  message: 'Inscrivez le premier apprenant à cette formation.',
                )
              else
                for (final enrollment in enrollments)
                  _EnrollmentRow(
                    enrollment: enrollment,
                    training: training,
                    onEdit: () => _editEnrollment(context, enrollment),
                    onPay: () => _pay(context, enrollment),
                    onPdf: () => _print(context, enrollment),
                    onDelete: () => _delete(context, enrollment),
                  ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _addEnrollment(BuildContext context) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _EnrollmentFormDialog(training: training),
    );
    if (!context.mounted || saved != true) return;
    showAppSnack(context, 'Apprenant inscrit.');
  }

  Future<void> _editEnrollment(
    BuildContext context,
    Enrollment enrollment,
  ) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _EnrollmentFormDialog(training: training, enrollment: enrollment),
    );
    if (!context.mounted || saved != true) return;
    showAppSnack(context, 'Inscription mise à jour.');
  }

  Future<void> _pay(BuildContext context, Enrollment enrollment) async {
    final store = context.read<AppStore>();
    final balance = store.remainingFor(PaymentSource.formation, enrollment.id);
    if (balance <= 0) {
      showAppSnack(context, 'Cette inscription est déjà entièrement réglée.');
      return;
    }
    final payment = await showPaymentDialog(
      context,
      sourceType: PaymentSource.formation,
      sourceId: enrollment.id,
      clientId: enrollment.clientId,
      clientName: enrollment.studentName,
      label: 'Formation — ${training.title}',
      balance: balance,
    );
    if (!context.mounted || payment == null) return;
    showPaymentRecorded(context, payment);
  }

  Future<void> _print(BuildContext context, Enrollment enrollment) async {
    final store = context.read<AppStore>();
    try {
      final invoice = store.ensureEnrollmentInvoice(enrollment.id);
      await PdfService.printInvoice(
        invoice: invoice,
        settings: store.settings,
        payments: store.payments
            .where(
              (payment) =>
                  payment.sourceType == PaymentSource.formation &&
                  payment.sourceId == enrollment.id,
            )
            .toList(),
      );
    } catch (error) {
      if (context.mounted) {
        showAppSnack(context, 'PDF impossible : $error', error: true);
      }
    }
  }

  Future<void> _delete(BuildContext context, Enrollment enrollment) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer l’inscription',
      message:
          'Supprimer l’inscription de « ${enrollment.studentName} » ? La suppression est refusée si un paiement ou une facture existe.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final deleted = context.read<AppStore>().deleteEnrollment(enrollment.id);
    if (!context.mounted) return;
    showAppSnack(
      context,
      deleted
          ? 'Inscription supprimée.'
          : 'Suppression impossible : un paiement ou une facture existe.',
      error: !deleted,
    );
  }
}

class _EnrollmentRow extends StatelessWidget {
  const _EnrollmentRow({
    required this.enrollment,
    required this.training,
    required this.onEdit,
    required this.onPay,
    required this.onPdf,
    required this.onDelete,
  });

  final Enrollment enrollment;
  final Training training;
  final VoidCallback onEdit;
  final VoidCallback onPay;
  final VoidCallback onPdf;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final theme = Theme.of(context);
    final settings = store.settings;
    final paid = store.paidFor(PaymentSource.formation, enrollment.id);
    final balance = (enrollment.fee - paid).clamp(0, double.infinity);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Row(
        children: [
          InitialsAvatar(name: enrollment.studentName, size: 38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  enrollment.studentName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${formatDate(enrollment.enrolledAt)}'
                  '${enrollment.phone.trim().isEmpty ? '' : ' • ${enrollment.phone}'}'
                  '${enrollment.note.trim().isEmpty ? '' : ' • ${enrollment.note}'}',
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
                formatMoney(
                  enrollment.fee,
                  symbol: settings.currencySymbol,
                  decimals: settings.currency == 'USD' ? 2 : 0,
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                balance <= 0
                    ? 'Payé'
                    : 'Solde ${formatMoney(balance, symbol: settings.currencySymbol)}',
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
                case 'edit':
                  onEdit();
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
                value: 'edit',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.edit_outlined, size: 18),
                  title: Text('Modifier'),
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
                  title: Text('Facture PDF'),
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

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 9,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

IconData _iconFor(TrainingCategory category) => switch (category) {
  TrainingCategory.informatique => Icons.computer_rounded,
  TrainingCategory.anglais => Icons.translate_rounded,
  TrainingCategory.bureautique => Icons.workspace_premium_rounded,
  TrainingCategory.autre => Icons.school_rounded,
};

class _TrainingFormDialog extends StatefulWidget {
  const _TrainingFormDialog({this.training});

  final Training? training;

  @override
  State<_TrainingFormDialog> createState() => _TrainingFormDialogState();
}

class _TrainingFormDialogState extends State<_TrainingFormDialog> {
  late final TextEditingController _title;
  late final TextEditingController _level;
  late final TextEditingController _trainer;
  late final TextEditingController _schedule;
  late final TextEditingController _fee;
  late final TextEditingController _capacity;
  late final TextEditingController _description;
  late TrainingCategory _category;
  DateTime? _startDate;
  DateTime? _endDate;
  String? _error;

  @override
  void initState() {
    super.initState();
    final training = widget.training;
    _title = TextEditingController(text: training?.title ?? '');
    _level = TextEditingController(text: training?.level ?? '');
    _trainer = TextEditingController(text: training?.trainer ?? '');
    _schedule = TextEditingController(text: training?.schedule ?? '');
    _fee = TextEditingController(
      text: training == null ? '' : training.fee.toStringAsFixed(0),
    );
    _capacity = TextEditingController(text: '${training?.capacity ?? 20}');
    _description = TextEditingController(text: training?.description ?? '');
    _category = training?.category ?? TrainingCategory.informatique;
    _startDate = training?.startDate;
    _endDate = training?.endDate;
  }

  @override
  void dispose() {
    _title.dispose();
    _level.dispose();
    _trainer.dispose();
    _schedule.dispose();
    _fee.dispose();
    _capacity.dispose();
    _description.dispose();
    super.dispose();
  }

  void _save() {
    final store = context.read<AppStore>();
    final fee = parseAmount(_fee.text);
    final capacity = parseIntValue(_capacity.text);
    if (fee == null || fee < 0) {
      setState(() => _error = 'Indiquez des frais valides.');
      return;
    }
    if (capacity == null || capacity <= 0) {
      setState(() => _error = 'La capacité doit être supérieure à zéro.');
      return;
    }
    try {
      if (widget.training == null) {
        store.addTraining(
          title: _title.text,
          category: _category,
          level: _level.text,
          trainer: _trainer.text,
          schedule: _schedule.text,
          startDate: _startDate,
          endDate: _endDate,
          fee: fee,
          capacity: capacity,
          description: _description.text,
        );
      } else {
        final existing = widget.training!;
        store.updateTraining(
          Training(
            id: existing.id,
            title: _title.text.trim(),
            category: _category,
            level: _level.text.trim(),
            trainer: _trainer.text.trim(),
            schedule: _schedule.text.trim(),
            startDate: _startDate,
            endDate: _endDate,
            fee: fee,
            capacity: capacity,
            description: _description.text.trim(),
            active: existing.active,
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
      title: widget.training == null
          ? 'Nouvelle formation'
          : 'Modifier la formation',
      subtitle: 'Session, formateur, dates et frais d’inscription.',
      maxWidth: 760,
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
            controller: _title,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Titre de la formation *',
              prefixIcon: Icon(Icons.school_outlined, size: 19),
            ),
          ),
          const SizedBox(height: 14),
          FormGrid(
            children: [
              AppDropdown<TrainingCategory>(
                label: 'Catégorie',
                icon: Icons.category_outlined,
                value: _category,
                items: [
                  for (final category in TrainingCategory.values)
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
                controller: _level,
                decoration: const InputDecoration(
                  labelText: 'Niveau',
                  prefixIcon: Icon(Icons.stairs_rounded, size: 19),
                ),
              ),
              TextField(
                controller: _trainer,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Formateur',
                  prefixIcon: Icon(Icons.person_outline_rounded, size: 19),
                ),
              ),
              TextField(
                controller: _schedule,
                decoration: const InputDecoration(
                  labelText: 'Horaire',
                  prefixIcon: Icon(Icons.schedule_rounded, size: 19),
                ),
              ),
              TextField(
                controller: _fee,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Frais d’inscription *',
                  prefixIcon: const Icon(Icons.payments_outlined, size: 19),
                  suffixText: settings.currencySymbol,
                ),
              ),
              TextField(
                controller: _capacity,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Capacité',
                  prefixIcon: Icon(Icons.groups_outlined, size: 19),
                ),
              ),
              AppDateField(
                label: 'Date de début',
                value: _startDate,
                onChanged: (value) => setState(() => _startDate = value),
              ),
              AppDateField(
                label: 'Date de fin',
                value: _endDate,
                onChanged: (value) => setState(() => _endDate = value),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _description,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Description',
              prefixIcon: Icon(Icons.notes_rounded, size: 19),
              alignLabelWithHint: true,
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

class _EnrollmentFormDialog extends StatefulWidget {
  const _EnrollmentFormDialog({required this.training, this.enrollment});

  final Training training;
  final Enrollment? enrollment;

  @override
  State<_EnrollmentFormDialog> createState() => _EnrollmentFormDialogState();
}

class _EnrollmentFormDialogState extends State<_EnrollmentFormDialog> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _fee;
  late final TextEditingController _note;
  String? _clientId;
  String? _error;

  @override
  void initState() {
    super.initState();
    final enrollment = widget.enrollment;
    _name = TextEditingController(text: enrollment?.studentName ?? '');
    _phone = TextEditingController(text: enrollment?.phone ?? '');
    _fee = TextEditingController(
      text: (enrollment?.fee ?? widget.training.fee).toStringAsFixed(0),
    );
    _note = TextEditingController(text: enrollment?.note ?? '');
    _clientId = enrollment?.clientId;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _fee.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final store = context.read<AppStore>();
    final fee = parseAmount(_fee.text);
    if (fee == null || fee < 0) {
      setState(() => _error = 'Indiquez des frais valides.');
      return;
    }
    try {
      if (widget.enrollment == null) {
        store.enrollStudent(
          trainingId: widget.training.id,
          studentName: _name.text,
          phone: _phone.text,
          clientId: _clientId,
          fee: fee,
          note: _note.text,
        );
      } else {
        final existing = widget.enrollment!;
        store.updateEnrollment(
          Enrollment(
            id: existing.id,
            trainingId: existing.trainingId,
            clientId: _clientId,
            studentName: _name.text.trim(),
            phone: _phone.text.trim(),
            enrolledAt: existing.enrolledAt,
            fee: fee,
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
    final store = context.watch<AppStore>();
    return AppDialog(
      title: widget.enrollment == null
          ? 'Inscrire un apprenant'
          : 'Modifier l’inscription',
      subtitle: widget.training.title,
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
          AppDropdown<String?>(
            label: 'Client enregistré (facultatif)',
            icon: Icons.people_alt_outlined,
            value: _clientId,
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('Saisie libre'),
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
                    _name.text = client.name;
                    _phone.text = client.phone;
                  }
                }
              });
            },
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nom de l’apprenant *',
              prefixIcon: Icon(Icons.person_outline_rounded, size: 19),
            ),
          ),
          const SizedBox(height: 14),
          FormGrid(
            children: [
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Téléphone',
                  prefixIcon: Icon(Icons.phone_outlined, size: 19),
                ),
              ),
              TextField(
                controller: _fee,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Frais convenus',
                  prefixIcon: const Icon(Icons.payments_outlined, size: 19),
                  suffixText: store.settings.currencySymbol,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _note,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Note',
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
