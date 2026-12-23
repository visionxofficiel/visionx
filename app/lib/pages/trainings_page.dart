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
import '../widgets/training_dialogs.dart';
import 'training_registry_page.dart';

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
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const TrainingRegistryPage(),
                ),
              ),
              icon: const Icon(Icons.workspace_premium_outlined, size: 18),
              label: const Text('Inscriptions & brevets'),
            ),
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
                    onEvaluation: () => _evaluate(context, enrollment),
                    onCertificate: () => _printCertificate(context, enrollment),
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
      builder: (_) => EnrollmentFormDialog(training: training),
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
          EnrollmentFormDialog(training: training, enrollment: enrollment),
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

  Future<void> _evaluate(BuildContext context, Enrollment enrollment) async {
    final store = context.read<AppStore>();
    final hadCertificate = enrollment.certificate != null;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => EnrollmentEvaluationDialog(enrollment: enrollment),
    );
    if (!context.mounted || saved != true) return;
    final updated = store.enrollmentById(enrollment.id);
    final issued = !hadCertificate && updated?.certificate != null;
    showAppSnack(
      context,
      issued
          ? 'Brevet ${updated!.certificate!.number} délivré.'
          : 'Évaluation enregistrée.',
    );
  }

  Future<void> _printCertificate(
    BuildContext context,
    Enrollment enrollment,
  ) async {
    final store = context.read<AppStore>();
    final current = store.enrollmentById(enrollment.id) ?? enrollment;
    final certificate = current.certificate;
    final training = store.trainingById(current.trainingId);
    if (certificate == null || training == null) {
      if (context.mounted) {
        showAppSnack(
          context,
          'Aucun brevet délivré pour cet apprenant.',
          error: true,
        );
      }
      return;
    }
    try {
      await PdfService.printCertificate(
        enrollment: current,
        training: training,
        certificate: certificate,
        settings: store.settings,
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
    required this.onEvaluation,
    required this.onCertificate,
    required this.onDelete,
  });

  final Enrollment enrollment;
  final Training training;
  final VoidCallback onEdit;
  final VoidCallback onPay;
  final VoidCallback onPdf;
  final VoidCallback onEvaluation;
  final VoidCallback onCertificate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final theme = Theme.of(context);
    final settings = store.settings;
    final paid = store.paidFor(PaymentSource.formation, enrollment.id);
    final balance = (enrollment.fee - paid).clamp(0, double.infinity);
    final certificate = enrollment.certificate;
    final score = enrollment.score;
    final progressLine = certificate != null
        ? (certificate.revoked
              ? 'Brevet ${certificate.number} révoqué'
              : 'Brevet ${certificate.number} • ${certificate.mention}')
        : score != null
        ? 'Note ${score.toStringAsFixed(2)}/20 • présence ${enrollment.attendancePercent} %'
        : null;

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
                  '${enrollment.displayRegistrationNumber} • ${formatDate(enrollment.enrolledAt)}'
                  '${enrollment.phone.trim().isEmpty ? '' : ' • ${enrollment.phone}'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 9.5,
                  ),
                ),
                if (progressLine != null)
                  Text(
                    progressLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: certificate != null
                          ? (certificate.revoked
                                ? AppColors.rose
                                : AppColors.green)
                          : theme.colorScheme.onSurfaceVariant,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                if (certificate != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: TextButton.icon(
                      onPressed: onCertificate,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: const Size(0, 28),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.download_rounded, size: 16),
                      label: const Text('Télécharger le brevet'),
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
                case 'evaluate':
                  onEvaluation();
                case 'certificate':
                  onCertificate();
                case 'delete':
                  onDelete();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'edit',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.edit_outlined, size: 18),
                  title: Text('Modifier'),
                ),
              ),
              const PopupMenuItem(
                value: 'pay',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.payments_outlined, size: 18),
                  title: Text('Encaisser'),
                ),
              ),
              const PopupMenuItem(
                value: 'pdf',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.picture_as_pdf_outlined, size: 18),
                  title: Text('Facture PDF'),
                ),
              ),
              if (certificate == null)
                const PopupMenuItem(
                  value: 'evaluate',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.fact_check_outlined, size: 18),
                    title: Text('Évaluation & brevet'),
                  ),
                )
              else
                const PopupMenuItem(
                  value: 'certificate',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.download_rounded, size: 18),
                    title: Text('Télécharger le brevet (PDF)'),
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
  late final TextEditingController _certificateTitle;
  late final TextEditingController _durationHours;
  late final TextEditingController _program;
  late final TextEditingController _passMark;
  late final TextEditingController _attendanceRequired;
  late final TextEditingController _signatoryName;
  late final TextEditingController _signatoryTitle;
  late final TextEditingController _trainerTitle;
  late final TextEditingController _certificateSection;
  late final TextEditingController _certificateOption;
  late final TextEditingController _certificateCity;
  late final TextEditingController _counterSignatoryName;
  late final TextEditingController _counterSignatoryTitle;
  late TrainingCategory _category;
  DateTime? _startDate;
  DateTime? _endDate;
  bool _requirePayment = true;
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
    _certificateTitle = TextEditingController(
      text:
          training?.certificateHeading ?? 'Brevet de capacité professionnelle',
    );
    _durationHours = TextEditingController(
      text: '${training?.durationHours ?? 0}',
    );
    _program = TextEditingController(text: training?.program ?? '');
    _passMark = TextEditingController(
      text: (training?.passMark ?? 10).toStringAsFixed(1),
    );
    _attendanceRequired = TextEditingController(
      text: '${training?.attendanceRequired ?? 80}',
    );
    _signatoryName = TextEditingController(text: training?.signatoryName ?? '');
    _signatoryTitle = TextEditingController(
      text: training?.signatoryTitle ?? 'Directeur Général',
    );
    _trainerTitle = TextEditingController(
      text: training?.trainerTitle ?? 'Formateur',
    );
    _certificateSection = TextEditingController(
      text: training?.certificateSection ?? '',
    );
    _certificateOption = TextEditingController(
      text: training?.certificateOption ?? '',
    );
    _certificateCity = TextEditingController(
      text: training?.certificateCity ?? '',
    );
    _counterSignatoryName = TextEditingController(
      text: training?.counterSignatoryName ?? '',
    );
    _counterSignatoryTitle = TextEditingController(
      text: training?.counterSignatoryTitle ?? 'Responsable Pédagogique',
    );
    _category = training?.category ?? TrainingCategory.informatique;
    _startDate = training?.startDate;
    _endDate = training?.endDate;
    _requirePayment = training?.requirePaymentForCertificate ?? true;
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
    _certificateTitle.dispose();
    _durationHours.dispose();
    _program.dispose();
    _passMark.dispose();
    _attendanceRequired.dispose();
    _signatoryName.dispose();
    _signatoryTitle.dispose();
    _trainerTitle.dispose();
    _certificateSection.dispose();
    _certificateOption.dispose();
    _certificateCity.dispose();
    _counterSignatoryName.dispose();
    _counterSignatoryTitle.dispose();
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
    final passMark = parseAmount(_passMark.text);
    if (passMark == null || passMark < 0 || passMark > 20) {
      setState(
        () => _error = 'La note minimale doit être comprise entre 0 et 20.',
      );
      return;
    }
    final attendance = parseIntValue(_attendanceRequired.text);
    if (attendance == null || attendance < 0 || attendance > 100) {
      setState(
        () => _error =
            'La présence minimale doit être comprise entre 0 et 100 %.',
      );
      return;
    }
    final duration = parseIntValue(_durationHours.text) ?? 0;
    if (duration < 0) {
      setState(() => _error = 'La durée en heures ne peut pas être négative.');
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
          certificateTitle: _certificateTitle.text,
          durationHours: duration,
          program: _program.text,
          passMark: passMark,
          attendanceRequired: attendance,
          requirePaymentForCertificate: _requirePayment,
          signatoryName: _signatoryName.text,
          signatoryTitle: _signatoryTitle.text,
          trainerTitle: _trainerTitle.text,
          certificateSection: _certificateSection.text,
          certificateOption: _certificateOption.text,
          certificateCity: _certificateCity.text,
          counterSignatoryName: _counterSignatoryName.text,
          counterSignatoryTitle: _counterSignatoryTitle.text,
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
            certificateTitle: _certificateTitle.text.trim().isEmpty
                ? 'Brevet de capacité professionnelle'
                : _certificateTitle.text.trim(),
            durationHours: duration,
            program: _program.text.trim(),
            passMark: passMark,
            attendanceRequired: attendance,
            requirePaymentForCertificate: _requirePayment,
            signatoryName: _signatoryName.text.trim(),
            signatoryTitle: _signatoryTitle.text.trim().isEmpty
                ? 'Directeur Général'
                : _signatoryTitle.text.trim(),
            trainerTitle: _trainerTitle.text.trim().isEmpty
                ? 'Formateur'
                : _trainerTitle.text.trim(),
            certificateSection: _certificateSection.text.trim(),
            certificateOption: _certificateOption.text.trim(),
            certificateCity: _certificateCity.text.trim(),
            counterSignatoryName: _counterSignatoryName.text.trim(),
            counterSignatoryTitle: _counterSignatoryTitle.text.trim().isEmpty
                ? 'Responsable Pédagogique'
                : _counterSignatoryTitle.text.trim(),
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
          const SizedBox(height: 18),
          Text(
            'BREVET DE FIN DE FORMATION',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _certificateTitle,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Intitulé du brevet',
              prefixIcon: Icon(Icons.workspace_premium_outlined, size: 19),
            ),
          ),
          const SizedBox(height: 14),
          FormGrid(
            children: [
              TextField(
                controller: _certificateSection,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Section / domaine',
                  hintText: 'Ex. Technique',
                  prefixIcon: Icon(Icons.category_outlined, size: 19),
                ),
              ),
              TextField(
                controller: _certificateOption,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Option / spécialité',
                  hintText: 'Ex. Informatique',
                  prefixIcon: Icon(Icons.account_tree_outlined, size: 19),
                ),
              ),
              TextField(
                controller: _certificateCity,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Lieu de délivrance',
                  hintText: 'Ex. Kinshasa',
                  prefixIcon: Icon(Icons.location_on_outlined, size: 19),
                ),
              ),
              TextField(
                controller: _counterSignatoryName,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Contresignataire',
                  hintText: 'Nom du responsable pédagogique',
                  prefixIcon: Icon(Icons.draw_outlined, size: 19),
                ),
              ),
              TextField(
                controller: _counterSignatoryTitle,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Fonction du contresignataire',
                  prefixIcon: Icon(Icons.badge_outlined, size: 19),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FormGrid(
            children: [
              TextField(
                controller: _durationHours,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Durée de la formation',
                  prefixIcon: Icon(Icons.timer_outlined, size: 19),
                  suffixText: 'heures',
                ),
              ),
              TextField(
                controller: _passMark,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Note minimale pour réussir',
                  prefixIcon: Icon(Icons.grade_outlined, size: 19),
                  suffixText: '/ 20',
                ),
              ),
              TextField(
                controller: _attendanceRequired,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Présence minimale',
                  prefixIcon: Icon(Icons.event_available_outlined, size: 19),
                  suffixText: '%',
                ),
              ),
              TextField(
                controller: _signatoryName,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Signataire du brevet',
                  prefixIcon: Icon(Icons.draw_outlined, size: 19),
                ),
              ),
              TextField(
                controller: _signatoryTitle,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Fonction du signataire',
                  prefixIcon: Icon(Icons.badge_outlined, size: 19),
                ),
              ),
              TextField(
                controller: _trainerTitle,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Fonction du formateur',
                  prefixIcon: Icon(Icons.co_present_outlined, size: 19),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _program,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Programme / compétences certifiées',
              helperText: 'Ce texte est imprimé sur le brevet.',
              prefixIcon: Icon(Icons.list_alt_rounded, size: 19),
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Theme.of(
                  context,
                ).colorScheme.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
            child: SwitchListTile.adaptive(
              value: _requirePayment,
              onChanged: (value) => setState(() => _requirePayment = value),
              title: const Text(
                'Exiger le paiement intégral',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              subtitle: const Text(
                'Le brevet ne peut être délivré que si les frais de formation sont soldés.',
              ),
              secondary: const Icon(Icons.account_balance_wallet_outlined),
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
