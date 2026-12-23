import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

/// Espace de suivi complet des apprenants : inscriptions, évaluations,
/// brevets et demandes envoyées depuis le site public.
class TrainingRegistryPage extends StatelessWidget {
  const TrainingRegistryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Inscriptions & brevets'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Inscriptions'),
              Tab(text: 'Brevets'),
              Tab(text: 'Demandes en ligne'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _RegistrationsTab(),
            _CertificatesTab(),
            _OnlineRequestsTab(),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Actions partagées
// ---------------------------------------------------------------------------

Future<void> _editEnrollment(
  BuildContext context,
  Enrollment enrollment,
  Training training,
) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) =>
        EnrollmentFormDialog(training: training, enrollment: enrollment),
  );
  if (!context.mounted || saved != true) return;
  showAppSnack(context, 'Inscription mise à jour.');
}

Future<void> _openEvaluation(
  BuildContext context,
  Enrollment enrollment,
) async {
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

Future<void> _printCertificatePdf(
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

Future<void> _payEnrollment(
  BuildContext context,
  Enrollment enrollment,
  Training training,
) async {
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

Future<void> _printEnrollmentInvoice(
  BuildContext context,
  Enrollment enrollment,
) async {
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

Future<void> _deleteEnrollment(
  BuildContext context,
  Enrollment enrollment,
) async {
  final confirmed = await showConfirmDialog(
    context,
    title: 'Supprimer l’inscription',
    message:
        'Supprimer l’inscription de « ${enrollment.studentName} » ? La suppression est refusée si un paiement, une facture ou un brevet existe.',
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
        : 'Suppression impossible : un paiement, une facture ou un brevet existe.',
    error: !deleted,
  );
}

// ---------------------------------------------------------------------------
// Onglet Inscriptions
// ---------------------------------------------------------------------------

class _RegistrationsTab extends StatefulWidget {
  const _RegistrationsTab();

  @override
  State<_RegistrationsTab> createState() => _RegistrationsTabState();
}

class _RegistrationsTabState extends State<_RegistrationsTab> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Enrollment> _filtered(AppStore store) {
    final query = _query.trim().toLowerCase();
    return store.sortedEnrollments.where((enrollment) {
      if (query.isEmpty) return true;
      final training = store.trainingById(enrollment.trainingId);
      return enrollment.studentName.toLowerCase().contains(query) ||
          enrollment.phone.toLowerCase().contains(query) ||
          enrollment.email.toLowerCase().contains(query) ||
          enrollment.registrationNumber.toLowerCase().contains(query) ||
          enrollment.status.label.toLowerCase().contains(query) ||
          (training?.title.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  Future<void> _newEnrollment() async {
    final training = await pickTraining(
      context,
      title: 'Nouvelle inscription',
      subtitle: 'Choisissez la formation à laquelle inscrire l’apprenant.',
    );
    if (!mounted || training == null) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => EnrollmentFormDialog(training: training),
    );
    if (!mounted || saved != true) return;
    showAppSnack(context, 'Apprenant inscrit.');
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final enrollments = _filtered(store);
    final inProgress = store.visibleEnrollments
        .where(
          (enrollment) =>
              enrollment.status == EnrollmentStatus.inscrit ||
              enrollment.status == EnrollmentStatus.enFormation,
        )
        .length;
    final total = store.visibleEnrollments.length;
    final certified = store.certificatesIssuedCount;
    final pending = store.certificatesPendingCount;

    return AppPage(
      children: [
        PageHeader(
          title: 'Inscriptions aux formations',
          subtitle:
              'Dossiers complets des apprenants : identité, frais, assiduité, note finale et délivrance du brevet.',
          actions: [
            FilledButton.icon(
              onPressed: _newEnrollment,
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
              label: const Text('Nouvelle inscription'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 180,
          children: [
            StatCard(
              label: 'Apprenants inscrits',
              value: '$total',
              icon: Icons.groups_rounded,
              color: AppColors.primary,
              caption: 'Toutes formations confondues',
            ),
            StatCard(
              label: 'En formation',
              value: '$inProgress',
              icon: Icons.school_rounded,
              color: AppColors.teal,
              caption: 'Inscriptions en cours',
            ),
            StatCard(
              label: 'Brevets délivrés',
              value: '$certified',
              icon: Icons.workspace_premium_rounded,
              color: AppColors.green,
              caption: 'Brevets valides',
            ),
            StatCard(
              label: 'Brevets à délivrer',
              value: '$pending',
              icon: Icons.pending_actions_rounded,
              color: AppColors.amber,
              caption: 'Critères déjà remplis',
            ),
          ],
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppSearchField(
                controller: _search,
                hint: 'Rechercher un apprenant, un n° d’inscription, une formation…',
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: 14),
              if (enrollments.isEmpty)
                const EmptyState(
                  icon: Icons.groups_outlined,
                  title: 'Aucune inscription',
                  message:
                      'Inscrivez un apprenant depuis une formation ou avec le bouton « Nouvelle inscription ».',
                )
              else
                for (final enrollment in enrollments)
                  _RegistrationTile(
                    enrollment: enrollment,
                    training: store.trainingById(enrollment.trainingId),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RegistrationTile extends StatelessWidget {
  const _RegistrationTile({required this.enrollment, required this.training});

  final Enrollment enrollment;
  final Training? training;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final theme = Theme.of(context);
    final certificate = enrollment.certificate;
    final score = enrollment.score;
    final paid = store.paidFor(PaymentSource.formation, enrollment.id);
    final balance = (enrollment.fee - paid).clamp(0, double.infinity);
    final color = _enrollmentStatusColor(enrollment);
    final statusLabel = certificate?.revoked == true
        ? 'Brevet révoqué'
        : enrollment.status.label;
    final trainingTitle = training?.title ?? 'Formation supprimée';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(
            alpha: 0.28,
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InitialsAvatar(name: enrollment.studentName, size: 38),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        enrollment.studentName,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      _Pill(label: statusLabel, color: color),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    trainingTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'N° ${enrollment.displayRegistrationNumber} • Inscrit le ${formatDate(enrollment.enrolledAt)}'
                    '${enrollment.phone.trim().isEmpty ? '' : ' • ${enrollment.phone}'}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (certificate != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      certificate.revoked
                          ? 'Brevet ${certificate.number} révoqué'
                          : 'Brevet ${certificate.number} • ${certificate.mention} • Code ${certificate.code}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: certificate.revoked
                            ? AppColors.rose
                            : AppColors.green,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ] else if (score != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Note ${score.toStringAsFixed(2)}/20 • présence ${enrollment.attendancePercent} %',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 3),
                  Text(
                    'Frais ${formatMoney(enrollment.fee, symbol: store.settings.currencySymbol, decimals: store.settings.currency == 'USD' ? 2 : 0)}'
                    ' • Payé ${formatMoney(paid, symbol: store.settings.currencySymbol, decimals: store.settings.currency == 'USD' ? 2 : 0)}'
                    '${balance > 0 ? ' • Solde ${formatMoney(balance, symbol: store.settings.currencySymbol, decimals: store.settings.currency == 'USD' ? 2 : 0)}' : ''}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: balance > 0
                          ? AppColors.rose
                          : AppColors.green,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Actions',
              onSelected: (value) {
                switch (value) {
                  case 'edit':
                    if (training != null) {
                      _editEnrollment(context, enrollment, training!);
                    }
                  case 'evaluate':
                    _openEvaluation(context, enrollment);
                  case 'certificate':
                    _printCertificatePdf(context, enrollment);
                  case 'pay':
                    if (training != null) {
                      _payEnrollment(context, enrollment, training!);
                    }
                  case 'invoice':
                    _printEnrollmentInvoice(context, enrollment);
                  case 'delete':
                    _deleteEnrollment(context, enrollment);
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'edit',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.edit_outlined, size: 18),
                    title: Text('Modifier le dossier'),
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
                      leading: Icon(
                        Icons.download_rounded,
                        size: 18,
                      ),
                      title: Text('Télécharger le brevet (PDF)'),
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
                  value: 'invoice',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.picture_as_pdf_outlined, size: 18),
                    title: Text('Facture PDF'),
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
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Onglet Brevets
// ---------------------------------------------------------------------------

class _CertificateEntry {
  const _CertificateEntry({
    required this.enrollment,
    required this.training,
    required this.certificate,
  });

  final Enrollment enrollment;
  final Training training;
  final TrainingCertificate certificate;
}

class _CertificatesTab extends StatefulWidget {
  const _CertificatesTab();

  @override
  State<_CertificatesTab> createState() => _CertificatesTabState();
}

class _CertificatesTabState extends State<_CertificatesTab> {
  final _search = TextEditingController();
  String _query = '';
  bool _publishing = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<_CertificateEntry> _allEntries(AppStore store) {
    final entries = <_CertificateEntry>[];
    for (final enrollment in store.sortedEnrollments) {
      final certificate = enrollment.certificate;
      if (certificate == null) continue;
      final training = store.trainingById(enrollment.trainingId);
      if (training == null) continue;
      entries.add(
        _CertificateEntry(
          enrollment: enrollment,
          training: training,
          certificate: certificate,
        ),
      );
    }
    entries.sort(
      (a, b) => b.certificate.issuedAt.compareTo(a.certificate.issuedAt),
    );
    return entries;
  }

  List<_CertificateEntry> _filtered(List<_CertificateEntry> entries) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return entries;
    return entries.where((entry) {
      return entry.enrollment.studentName.toLowerCase().contains(query) ||
          entry.training.title.toLowerCase().contains(query) ||
          entry.certificate.number.toLowerCase().contains(query) ||
          entry.certificate.code.toLowerCase().contains(query) ||
          entry.certificate.mention.toLowerCase().contains(query);
    }).toList();
  }

  Future<void> _publishAll() async {
    final store = context.read<AppStore>();
    if (!store.cloudConnected) {
      showAppSnack(
        context,
        'Connectez Supabase dans Paramètres → Base de données pour publier les brevets.',
        error: true,
      );
      return;
    }
    if (_publishing) return;
    setState(() => _publishing = true);
    try {
      final count = await store.publishCertificatesToCloud();
      if (!mounted) return;
      showAppSnack(
        context,
        count == 0
            ? 'Aucun brevet à publier pour le moment.'
            : '$count brevet(s) publié(s) dans le registre en ligne.',
      );
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, 'Publication impossible : $error', error: true);
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final all = _allEntries(store);
    final entries = _filtered(all);
    final valid = store.certificatesIssuedCount;
    final revoked = store.certificatesRevokedCount;
    final pending = store.certificatesPendingCount;

    return AppPage(
      children: [
        PageHeader(
          title: 'Brevets délivrés',
          subtitle:
              'Chaque brevet reçoit un numéro et un code uniques, un QR code de vérification et une trace dans le journal d’audit.',
          actions: [
            OutlinedButton.icon(
              onPressed: _publishing ? null : _publishAll,
              icon: _publishing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.cloud_upload_outlined, size: 18),
              label: const Text('Publier au registre en ligne'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 180,
          children: [
            StatCard(
              label: 'Brevets valides',
              value: '$valid',
              icon: Icons.verified_rounded,
              color: AppColors.green,
              caption: 'Publiés ou prêts à imprimer',
            ),
            StatCard(
              label: 'Brevets révoqués',
              value: '$revoked',
              icon: Icons.gpp_bad_outlined,
              color: AppColors.rose,
              caption: 'Retirés du registre valide',
            ),
            StatCard(
              label: 'Brevets à délivrer',
              value: '$pending',
              icon: Icons.pending_actions_rounded,
              color: AppColors.amber,
              caption: 'Critères déjà remplis',
            ),
          ],
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppSearchField(
                controller: _search,
                hint:
                    'Rechercher un apprenant, un n° de brevet, un code de vérification…',
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: 14),
              if (entries.isEmpty)
                EmptyState(
                  icon: Icons.workspace_premium_outlined,
                  title: all.isEmpty
                      ? 'Aucun brevet délivré'
                      : 'Aucun résultat',
                  message: all.isEmpty
                      ? 'Renseignez l’assiduité et la note finale d’un apprenant, puis délivrez son brevet depuis l’onglet Inscriptions.'
                      : 'Modifiez votre recherche pour retrouver un brevet.',
                )
              else
                for (final entry in entries)
                  _CertificateTile(entry: entry),
            ],
          ),
        ),
      ],
    );
  }
}

class _CertificateTile extends StatelessWidget {
  const _CertificateTile({required this.entry});

  final _CertificateEntry entry;

  Future<void> _copyCode(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: entry.certificate.code));
    if (!context.mounted) return;
    showAppSnack(
      context,
      'Code ${entry.certificate.code} copié dans le presse-papiers.',
    );
  }

  Future<void> _revoke(BuildContext context) async {
    final store = context.read<AppStore>();
    if (!store.isAdmin) {
      showAppSnack(
        context,
        'Seul le DG peut révoquer un brevet.',
        error: true,
      );
      return;
    }
    final reason = await showReasonDialog(
      context,
      title: 'Révoquer le brevet',
      message:
          'Révoquer le brevet ${entry.certificate.number} de ${entry.enrollment.studentName} ? Le brevet restera consultable avec la mention « révoqué ».',
      confirmLabel: 'Révoquer',
      hint: 'Motif de la révocation',
      destructive: true,
    );
    if (reason == null || !context.mounted) return;
    try {
      store.revokeCertificate(entry.enrollment.id, reason: reason);
      if (!context.mounted) return;
      showAppSnack(
        context,
        'Brevet ${entry.certificate.number} révoqué.',
      );
    } on StateError catch (error) {
      if (!context.mounted) return;
      showAppSnack(context, error.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final theme = Theme.of(context);
    final certificate = entry.certificate;
    final color = certificate.revoked ? AppColors.rose : AppColors.green;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(
            alpha: 0.28,
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: color.withValues(alpha: 0.28),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    certificate.revoked
                        ? Icons.gpp_bad_outlined
                        : Icons.workspace_premium_rounded,
                    color: color,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            entry.enrollment.studentName,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          _Pill(
                            label: certificate.revoked ? 'RÉVOQUÉ' : 'VALIDE',
                            color: color,
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        entry.training.title,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${certificate.number} • Délivré le ${formatDate(certificate.issuedAt)}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Pill(
                  label: 'Note ${certificate.score.toStringAsFixed(2)}/20',
                  color: AppColors.primary,
                ),
                _Pill(
                  label: certificate.mention,
                  color: AppColors.violet,
                ),
                _Pill(
                  label: 'Assiduité ${certificate.attendancePercent} %',
                  color: AppColors.teal,
                ),
                _Pill(
                  label: 'Code ${certificate.code}',
                  color: AppColors.slate,
                ),
              ],
            ),
            if (certificate.revoked && certificate.revokedReason.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Motif de révocation : ${certificate.revokedReason}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.rose,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Text(
              'Délivré par ${certificate.issuedBy}'
              '${certificate.revokedAt == null ? '' : ' • Révoqué le ${formatDate(certificate.revokedAt)}'}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: () =>
                      _printCertificatePdf(context, entry.enrollment),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.download_rounded, size: 17),
                  label: const Text('Télécharger le brevet'),
                ),
                IconButton(
                  tooltip: 'Copier le code de vérification',
                  onPressed: () => _copyCode(context),
                  icon: const Icon(Icons.copy_rounded),
                ),
                if (store.isAdmin && !certificate.revoked)
                  IconButton(
                    tooltip: 'Révoquer le brevet',
                    onPressed: () => _revoke(context),
                    icon: const Icon(
                      Icons.gpp_bad_outlined,
                      color: AppColors.rose,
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

// ---------------------------------------------------------------------------
// Onglet Demandes en ligne
// ---------------------------------------------------------------------------

class _OnlineRequestsTab extends StatefulWidget {
  const _OnlineRequestsTab();

  @override
  State<_OnlineRequestsTab> createState() => _OnlineRequestsTabState();
}

class _OnlineRequestsTabState extends State<_OnlineRequestsTab> {
  List<Map<String, dynamic>> _requests = [];
  bool _loading = false;
  bool _loaded = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (_loading || !mounted) return;
    final store = context.read<AppStore>();
    if (!store.cloudConnected) {
      setState(() {
        _loaded = true;
        _requests = [];
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final requests = await store.fetchOnlineRegistrations();
      if (!mounted) return;
      setState(() {
        _requests = requests;
        _loading = false;
        _loaded = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loaded = true;
        _error = 'Chargement impossible : $error';
      });
    }
  }

  Future<void> _import(Map<String, dynamic> request) async {
    final store = context.read<AppStore>();
    final name = _field(request, 'student_name');
    final training = await pickTraining(
      context,
      title: 'Importer la demande',
      subtitle:
          'Demande de ${name.isEmpty ? 'un apprenant' : name} • ${_field(request, 'training_title')}',
      preselectedTitle: _field(request, 'training_title'),
    );
    if (!mounted || training == null) return;
    try {
      final enrollment = await store.importOnlineRegistration(
        request,
        trainingId: training.id,
      );
      if (!mounted) return;
      final id = _field(request, 'id');
      setState(() {
        _requests.removeWhere((item) => _field(item, 'id') == id);
      });
      showAppSnack(
        context,
        '${enrollment.studentName} inscrit(e) à ${training.title}.',
      );
    } on StateError catch (error) {
      if (!mounted) return;
      showAppSnack(context, error.message, error: true);
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, 'Import impossible : $error', error: true);
    }
  }

  Future<void> _ignore(Map<String, dynamic> request) async {
    final store = context.read<AppStore>();
    final name = _field(request, 'student_name');
    final confirmed = await showConfirmDialog(
      context,
      title: 'Ignorer la demande',
      message:
          'Marquer comme traitée la demande de ${name.isEmpty ? 'cet apprenant' : name} sans créer d’inscription ?',
      confirmLabel: 'Ignorer',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await store.ignoreOnlineRegistration(_field(request, 'id'));
      if (!mounted) return;
      final id = _field(request, 'id');
      setState(() {
        _requests.removeWhere((item) => _field(item, 'id') == id);
      });
      showAppSnack(context, 'Demande marquée comme ignorée.');
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, 'Action impossible : $error', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final connected = store.cloudConnected;
    return AppPage(
      children: [
        PageHeader(
          title: 'Demandes d’inscription en ligne',
          subtitle:
              'Demandes envoyées depuis le formulaire public des formations. Importez-les dans la formation correspondante en un clic.',
          actions: [
            OutlinedButton.icon(
              onPressed: _loading || !connected ? null : _load,
              icon: _loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Actualiser'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (!connected)
          const InfoBanner(
            message:
                'La connexion Supabase n’est pas active. Connectez la base dans Paramètres → Base de données, puis exécutez le script supabase/setup.sql pour recevoir les demandes du site.',
            color: AppColors.amber,
            icon: Icons.cloud_off_rounded,
          )
        else if (!_loaded || _loading)
          const AppCard(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: Center(child: CircularProgressIndicator()),
            ),
          )
        else if (_error != null)
          InfoBanner(
            message:
                '$_error\nVérifiez que la table visionx_registrations a été créée avec le script supabase/setup.sql.',
            color: AppColors.rose,
            icon: Icons.error_outline_rounded,
          )
        else if (_requests.isEmpty)
          AppCard(
            child: EmptyState(
              icon: Icons.mark_email_unread_outlined,
              title: 'Aucune demande en attente',
              message:
                  'Les nouvelles demandes envoyées depuis la page publique « Formations » apparaîtront ici.',
              action: OutlinedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Actualiser'),
              ),
            ),
          )
        else
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final request in _requests)
                  _OnlineRequestTile(
                    request: request,
                    onImport: () => _import(request),
                    onIgnore: () => _ignore(request),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _OnlineRequestTile extends StatelessWidget {
  const _OnlineRequestTile({
    required this.request,
    required this.onImport,
    required this.onIgnore,
  });

  final Map<String, dynamic> request;
  final VoidCallback onImport;
  final VoidCallback onIgnore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = _field(request, 'student_name');
    final trainingTitle = _field(request, 'training_title');
    final phone = _field(request, 'phone');
    final email = _field(request, 'email');
    final birthDate = _field(request, 'birth_date');
    final birthPlace = _field(request, 'birth_place');
    final gender = _field(request, 'gender');
    final address = _field(request, 'address');
    final idNumber = _field(request, 'id_number');
    final message = _field(request, 'message');
    final createdAt = DateTime.tryParse(_field(request, 'created_at'));
    final birthLine = [
      if (birthDate.isNotEmpty) 'Né(e) le ${formatDate(DateTime.tryParse(birthDate))}',
      if (birthPlace.isNotEmpty) 'à $birthPlace',
      if (gender.isNotEmpty) gender,
    ].join(' ');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(
            alpha: 0.28,
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InitialsAvatar(name: name.isEmpty ? '?' : name, size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name.isEmpty ? 'Nom non renseigné' : name,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        trainingTitle.isEmpty
                            ? 'Formation non précisée'
                            : trainingTitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (createdAt != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Reçue le ${formatDateTime(createdAt.toLocal())}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (phone.isNotEmpty)
                  _Pill(label: 'Tél. $phone', color: AppColors.primary),
                if (email.isNotEmpty)
                  _Pill(label: email, color: AppColors.teal),
                if (idNumber.isNotEmpty)
                  _Pill(label: 'Pièce : $idNumber', color: AppColors.slate),
              ],
            ),
            if (birthLine.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                birthLine.trim(),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (address.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                'Adresse : $address',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (message.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Message : $message',
                style: theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                OutlinedButton.icon(
                  onPressed: onIgnore,
                  icon: const Icon(Icons.close_rounded, size: 17),
                  label: const Text('Ignorer'),
                ),
                FilledButton.icon(
                  onPressed: onImport,
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                  label: const Text('Importer'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Helpers visuels
// ---------------------------------------------------------------------------

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 9.5,
        ),
      ),
    );
  }
}

Color _enrollmentStatusColor(Enrollment enrollment) {
  final certificate = enrollment.certificate;
  if (certificate != null) {
    return certificate.revoked ? AppColors.rose : AppColors.green;
  }
  return switch (enrollment.status) {
    EnrollmentStatus.inscrit => AppColors.primary,
    EnrollmentStatus.enFormation => AppColors.teal,
    EnrollmentStatus.termine => AppColors.violet,
    EnrollmentStatus.certifie => AppColors.green,
    EnrollmentStatus.abandonne => AppColors.rose,
  };
}

String _field(Map<String, dynamic> request, String key) =>
    request[key]?.toString().trim() ?? '';
