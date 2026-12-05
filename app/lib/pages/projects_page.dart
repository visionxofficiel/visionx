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

class ProjectsPage extends StatefulWidget {
  const ProjectsPage({super.key});

  @override
  State<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends State<ProjectsPage> {
  final _search = TextEditingController();
  String _query = '';
  ProjectStatus? _status;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Project> _filtered(AppStore store) {
    final query = _query.trim().toLowerCase();
    return store.sortedProjects.where((project) {
      if (_status != null && project.status != _status) return false;
      if (query.isEmpty) return true;
      return project.name.toLowerCase().contains(query) ||
          project.clientName.toLowerCase().contains(query) ||
          project.type.label.toLowerCase().contains(query) ||
          project.assignedTo.toLowerCase().contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final projects = _filtered(store);
    final active = store.projects
        .where(
          (project) =>
              project.status == ProjectStatus.enCours ||
              project.status == ProjectStatus.attenteClient,
        )
        .toList();
    final totalBudget = store.projects
        .where((project) => project.status != ProjectStatus.annule)
        .fold<double>(0, (sum, project) => sum + project.budget);
    final collected = store.payments
        .where((payment) => payment.sourceType == PaymentSource.projet)
        .fold<double>(0, (sum, payment) => sum + payment.amount);
    final openTasks = store.projects.fold<int>(
      0,
      (sum, project) => sum + project.tasks.where((task) => !task.done).length,
    );

    String money(double value) => formatMoney(
      value,
      symbol: store.settings.currencySymbol,
      decimals: store.settings.currency == 'USD' ? 2 : 0,
    );

    return AppPage(
      children: [
        PageHeader(
          title: 'Projets numériques',
          subtitle:
              'Sites web, applications et logiciels : devis, production, tâches et facturation.',
          actions: [
            FilledButton.icon(
              onPressed: () => _openForm(context),
              icon: const Icon(Icons.rocket_launch_rounded, size: 18),
              label: const Text('Nouveau projet'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 220,
          children: [
            StatCard(
              label: 'Projets actifs',
              value: '${active.length}',
              icon: Icons.rocket_launch_rounded,
              color: AppColors.primary,
              caption: '${store.projects.length} projet(s) au total',
            ),
            StatCard(
              label: 'Carnet de commandes',
              value: money(totalBudget),
              icon: Icons.request_quote_rounded,
              color: AppColors.violet,
              caption: 'Budgets hors projets annulés',
            ),
            StatCard(
              label: 'Encaissé',
              value: money(collected),
              icon: Icons.payments_rounded,
              color: AppColors.green,
              caption: 'Paiements reçus sur projets',
            ),
            StatCard(
              label: 'Tâches ouvertes',
              value: '$openTasks',
              icon: Icons.checklist_rounded,
              color: openTasks == 0 ? AppColors.teal : AppColors.amber,
              caption: 'À traiter par l’équipe',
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
                  final filter = AppDropdown<ProjectStatus?>(
                    label: 'Statut',
                    icon: Icons.filter_alt_rounded,
                    value: _status,
                    items: [
                      const DropdownMenuItem<ProjectStatus?>(
                        value: null,
                        child: Text('Tous les statuts'),
                      ),
                      for (final status in ProjectStatus.values)
                        DropdownMenuItem<ProjectStatus?>(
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
                          hint: 'Rechercher un projet, un client…',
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
                        hint: 'Rechercher un projet…',
                        onChanged: (value) => setState(() => _query = value),
                      ),
                      const SizedBox(height: 10),
                      filter,
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              if (projects.isEmpty)
                const EmptyState(
                  icon: Icons.rocket_launch_outlined,
                  title: 'Aucun projet',
                  message:
                      'Créez un projet pour suivre les tâches, le budget et les paiements.',
                )
              else
                ResponsiveGrid(
                  minItemWidth: 340,
                  spacing: 14,
                  children: [
                    for (final project in projects)
                      _ProjectCard(
                        project: project,
                        onOpen: () => _openDetails(context, project),
                        onEdit: () => _openForm(context, project: project),
                        onStatus: () => _changeStatus(context, project),
                        onPay: () => _pay(context, project),
                        onPdf: () => _print(context, project),
                        onDelete: () => _delete(context, project),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openForm(BuildContext context, {Project? project}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ProjectFormDialog(project: project),
    );
    if (!context.mounted || saved != true) return;
    showAppSnack(
      context,
      project == null ? 'Projet créé.' : 'Projet mis à jour.',
    );
  }

  Future<void> _changeStatus(BuildContext context, Project project) async {
    final selected = await showDialog<ProjectStatus>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text('Statut de ${project.name}'),
        children: [
          for (final status in ProjectStatus.values)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop(status),
              child: Row(
                children: [
                  Icon(
                    Icons.circle,
                    size: 12,
                    color: projectStatusColor(status),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(status.label)),
                  if (status == project.status)
                    const Icon(Icons.check_rounded, size: 18),
                ],
              ),
            ),
        ],
      ),
    );
    if (!context.mounted || selected == null) return;
    context.read<AppStore>().setProjectStatus(project.id, selected);
    showAppSnack(context, 'Statut mis à jour : ${selected.label}.');
  }

  Future<void> _pay(BuildContext context, Project project) async {
    final store = context.read<AppStore>();
    final balance = store.remainingFor(PaymentSource.projet, project.id);
    if (balance <= 0) {
      showAppSnack(context, 'Ce projet est déjà entièrement réglé.');
      return;
    }
    final payment = await showPaymentDialog(
      context,
      sourceType: PaymentSource.projet,
      sourceId: project.id,
      clientId: project.clientId,
      clientName: project.clientName,
      label: 'Projet ${project.name}',
      balance: balance,
    );
    if (!context.mounted || payment == null) return;
    showPaymentRecorded(context, payment);
  }

  Future<void> _print(BuildContext context, Project project) async {
    final store = context.read<AppStore>();
    try {
      final invoice =
          store.invoiceFor(PaymentSource.projet, project.id) ??
          (project.status == ProjectStatus.annule
              ? null
              : store.ensureProjectInvoice(project.id));
      if (invoice == null) {
        if (context.mounted) {
          showAppSnack(
            context,
            'Aucune facture disponible pour ce projet annulé.',
            error: true,
          );
        }
        return;
      }
      await PdfService.printInvoice(
        invoice: invoice,
        settings: store.settings,
        payments: store.payments
            .where(
              (payment) =>
                  payment.sourceType == PaymentSource.projet &&
                  payment.sourceId == project.id,
            )
            .toList(),
      );
    } catch (error) {
      if (context.mounted) {
        showAppSnack(context, 'PDF impossible : $error', error: true);
      }
    }
  }

  Future<void> _delete(BuildContext context, Project project) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer le projet',
      message:
          'Supprimer « ${project.name} » ? La suppression est refusée si un paiement ou une facture existe.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final deleted = context.read<AppStore>().deleteProject(project.id);
    if (!context.mounted) return;
    showAppSnack(
      context,
      deleted
          ? 'Projet supprimé.'
          : 'Suppression impossible : un paiement ou une facture existe.',
      error: !deleted,
    );
  }

  void _openDetails(BuildContext context, Project project) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AppDialog(
        title: project.name,
        subtitle: '${project.clientName} • ${project.type.label}',
        maxWidth: 860,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Fermer'),
          ),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _print(context, project);
            },
            icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
            label: const Text('Facture PDF'),
          ),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _openForm(context, project: project);
            },
            icon: const Icon(Icons.edit_rounded, size: 17),
            label: const Text('Modifier'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _pay(context, project);
            },
            icon: const Icon(Icons.payments_rounded, size: 17),
            label: const Text('Encaisser'),
          ),
        ],
        child: Consumer<AppStore>(
          builder: (context, store, _) {
            final current = store.projectById(project.id) ?? project;
            final paid = store.paidFor(PaymentSource.projet, current.id);
            final balance = (current.budget - paid)
                .clamp(0, double.infinity)
                .toDouble();
            final payments = store.payments
                .where(
                  (payment) =>
                      payment.sourceType == PaymentSource.projet &&
                      payment.sourceId == current.id,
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
                      label: current.status.label,
                      color: projectStatusColor(current.status),
                    ),
                    StatusChip(
                      label: current.type.label,
                      color: AppColors.violet,
                      icon: Icons.rocket_launch_rounded,
                    ),
                    if (current.deadline != null)
                      StatusChip(
                        label: 'Échéance ${formatDate(current.deadline)}',
                        color:
                            current.status != ProjectStatus.termine &&
                                daysUntil(current.deadline) < 0
                            ? AppColors.rose
                            : AppColors.teal,
                        icon: Icons.event_rounded,
                      ),
                    if (current.assignedTo.trim().isNotEmpty)
                      StatusChip(
                        label: current.assignedTo,
                        color: AppColors.primary,
                        icon: Icons.badge_outlined,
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
                      value: current.clientName,
                      icon: Icons.person_outline_rounded,
                    ),
                    LabelValue(
                      label: 'Budget',
                      value: formatMoney(
                        current.budget,
                        symbol: store.settings.currencySymbol,
                      ),
                      icon: Icons.request_quote_outlined,
                    ),
                    LabelValue(
                      label: 'Payé',
                      value: formatMoney(
                        paid,
                        symbol: store.settings.currencySymbol,
                      ),
                      icon: Icons.payments_outlined,
                    ),
                    LabelValue(
                      label: 'Solde',
                      value: formatMoney(
                        balance,
                        symbol: store.settings.currencySymbol,
                      ),
                      icon: Icons.account_balance_wallet_outlined,
                    ),
                    LabelValue(
                      label: 'Début',
                      value: formatDate(current.startDate),
                      icon: Icons.event_available_outlined,
                    ),
                    LabelValue(
                      label: 'Livraison',
                      value: formatDate(current.deadline),
                      icon: Icons.event_outlined,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: current.progress,
                    minHeight: 7,
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    color: projectStatusColor(current.status),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${(current.progress * 100).round()} % • ${current.completedTasks}/${current.tasks.length} tâche(s) terminée(s)',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 9.5,
                  ),
                ),
                if (current.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  LabelValue(
                    label: 'Description',
                    value: current.description,
                    icon: Icons.notes_rounded,
                    maxLines: 5,
                  ),
                ],
                if (current.notes.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  LabelValue(
                    label: 'Notes internes',
                    value: current.notes,
                    icon: Icons.sticky_note_2_outlined,
                    maxLines: 5,
                  ),
                ],
                const SizedBox(height: 18),
                SectionTitle(
                  title: 'Tâches',
                  subtitle:
                      '${current.tasks.where((task) => !task.done).length} tâche(s) en cours',
                  action: TextButton.icon(
                    onPressed: () => _addTask(context, current),
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text('Ajouter'),
                  ),
                ),
                const SizedBox(height: 6),
                if (current.tasks.isEmpty)
                  const EmptyState(
                    icon: Icons.checklist_outlined,
                    title: 'Aucune tâche',
                    message:
                        'Découpez le projet en tâches pour suivre l’avancement.',
                  )
                else
                  for (final task in current.tasks)
                    CheckboxListTile(
                      value: task.done,
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(
                        task.title,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          decoration: task.done
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      subtitle: task.dueDate == null
                          ? null
                          : Text(
                              'Échéance ${formatDate(task.dueDate)}',
                              style: Theme.of(
                                context,
                              ).textTheme.labelSmall?.copyWith(fontSize: 9.5),
                            ),
                      secondary: IconButton(
                        tooltip: 'Supprimer la tâche',
                        onPressed: () {
                          store.deleteProjectTask(current.id, task.id);
                        },
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                        ),
                      ),
                      onChanged: (_) {
                        store.toggleProjectTask(current.id, task.id);
                      },
                    ),
                if (payments.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const SectionTitle(
                    title: 'Paiements',
                    subtitle: 'Encaissements reçus sur ce projet',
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

  Future<void> _addTask(BuildContext context, Project project) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _TaskFormDialog(project: project),
    );
    if (!context.mounted || saved != true) return;
    showAppSnack(context, 'Tâche ajoutée.');
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.project,
    required this.onOpen,
    required this.onEdit,
    required this.onStatus,
    required this.onPay,
    required this.onPdf,
    required this.onDelete,
  });

  final Project project;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onStatus;
  final VoidCallback onPay;
  final VoidCallback onPdf;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final theme = Theme.of(context);
    final settings = store.settings;
    final paid = store.paidFor(PaymentSource.projet, project.id);
    final balance = (project.budget - paid).clamp(0, double.infinity);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onOpen,
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.55),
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
                    color: projectStatusColor(
                      project.status,
                    ).withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _iconFor(project.type),
                    color: projectStatusColor(project.status),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        project.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${project.clientName} • ${project.type.label}',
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
                      value: 'open',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.visibility_outlined, size: 18),
                        title: Text('Voir le projet'),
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
            if (project.description.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                project.description,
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
                StatusChip(
                  label: project.status.label,
                  color: projectStatusColor(project.status),
                  dense: true,
                ),
                if (project.deadline != null)
                  StatusChip(
                    label: formatDate(project.deadline),
                    color:
                        project.status != ProjectStatus.termine &&
                            daysUntil(project.deadline) < 0
                        ? AppColors.rose
                        : AppColors.teal,
                    dense: true,
                    icon: Icons.event_rounded,
                  ),
                if (project.assignedTo.trim().isNotEmpty)
                  StatusChip(
                    label: project.assignedTo,
                    color: AppColors.primary,
                    dense: true,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: project.progress,
                minHeight: 6,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                color: projectStatusColor(project.status),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${(project.progress * 100).round()} % • ${project.completedTasks}/${project.tasks.length} tâche(s)',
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
                          project.budget,
                          symbol: settings.currencySymbol,
                          decimals: settings.currency == 'USD' ? 2 : 0,
                        ),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                      Text(
                        balance <= 0
                            ? 'Payé'
                            : 'Reste ${formatMoney(balance, symbol: settings.currencySymbol)}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: balance <= 0
                              ? AppColors.green
                              : AppColors.rose,
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton(
                  onPressed: onOpen,
                  child: const Text('Ouvrir', style: TextStyle(fontSize: 11)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

IconData _iconFor(ProjectType type) => switch (type) {
  ProjectType.siteWeb => Icons.language_rounded,
  ProjectType.applicationMobile => Icons.phone_android_rounded,
  ProjectType.applicationDesktop => Icons.desktop_windows_rounded,
  ProjectType.logiciel => Icons.terminal_rounded,
  ProjectType.autre => Icons.rocket_launch_rounded,
};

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

class _TaskFormDialog extends StatefulWidget {
  const _TaskFormDialog({required this.project});

  final Project project;

  @override
  State<_TaskFormDialog> createState() => _TaskFormDialogState();
}

class _TaskFormDialogState extends State<_TaskFormDialog> {
  final _title = TextEditingController();
  DateTime? _dueDate;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _save() {
    if (_title.text.trim().isEmpty) {
      setState(() => _error = 'Le titre de la tâche est obligatoire.');
      return;
    }
    context.read<AppStore>().addProjectTask(
      widget.project.id,
      _title.text,
      _dueDate,
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: 'Nouvelle tâche',
      subtitle: widget.project.name,
      maxWidth: 480,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Annuler'),
        ),
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Ajouter'),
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
              labelText: 'Titre de la tâche *',
              prefixIcon: Icon(Icons.checklist_rounded, size: 19),
            ),
          ),
          const SizedBox(height: 14),
          AppDateField(
            label: 'Échéance (facultatif)',
            value: _dueDate,
            onChanged: (value) => setState(() => _dueDate = value),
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

class _ProjectFormDialog extends StatefulWidget {
  const _ProjectFormDialog({this.project});

  final Project? project;

  @override
  State<_ProjectFormDialog> createState() => _ProjectFormDialogState();
}

class _ProjectFormDialogState extends State<_ProjectFormDialog> {
  late final TextEditingController _name;
  late final TextEditingController _clientName;
  late final TextEditingController _budget;
  late final TextEditingController _assignedTo;
  late final TextEditingController _description;
  late final TextEditingController _notes;
  String? _clientId;
  ProjectType _type = ProjectType.siteWeb;
  ProjectStatus _status = ProjectStatus.devis;
  DateTime? _startDate;
  DateTime? _deadline;
  String? _error;

  @override
  void initState() {
    super.initState();
    final project = widget.project;
    _name = TextEditingController(text: project?.name ?? '');
    _clientName = TextEditingController(text: project?.clientName ?? '');
    _budget = TextEditingController(
      text: project == null ? '' : project.budget.toStringAsFixed(0),
    );
    _assignedTo = TextEditingController(text: project?.assignedTo ?? '');
    _description = TextEditingController(text: project?.description ?? '');
    _notes = TextEditingController(text: project?.notes ?? '');
    _clientId = project?.clientId;
    _type = project?.type ?? ProjectType.siteWeb;
    _status = project?.status ?? ProjectStatus.devis;
    _startDate = project?.startDate ?? DateTime.now();
    _deadline = project?.deadline;
  }

  @override
  void dispose() {
    _name.dispose();
    _clientName.dispose();
    _budget.dispose();
    _assignedTo.dispose();
    _description.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    final store = context.read<AppStore>();
    final budget = parseAmount(_budget.text);
    if (budget == null || budget < 0) {
      setState(() => _error = 'Indiquez un budget valide.');
      return;
    }
    try {
      if (widget.project == null) {
        store.addProject(
          name: _name.text,
          clientId: _clientId,
          clientName: _clientName.text,
          type: _type,
          description: _description.text,
          budget: budget,
          startDate: _startDate,
          deadline: _deadline,
          status: _status,
          assignedTo: _assignedTo.text,
          notes: _notes.text,
        );
      } else {
        final existing = widget.project!;
        store.updateProject(
          Project(
            id: existing.id,
            name: _name.text.trim(),
            clientId: _clientId,
            clientName: _clientName.text.trim().isEmpty
                ? 'Client de passage'
                : _clientName.text.trim(),
            type: _type,
            description: _description.text.trim(),
            budget: budget,
            startDate: _startDate ?? existing.startDate,
            deadline: _deadline,
            status: _status,
            assignedTo: _assignedTo.text.trim(),
            tasks: existing.tasks,
            notes: _notes.text.trim(),
            createdAt: existing.createdAt,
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
    final settings = store.settings;
    return AppDialog(
      title: widget.project == null ? 'Nouveau projet' : 'Modifier le projet',
      subtitle: 'Cadrage, budget, délais et affectation.',
      maxWidth: 820,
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
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Nom du projet *',
              prefixIcon: Icon(Icons.rocket_launch_outlined, size: 19),
            ),
          ),
          const SizedBox(height: 14),
          FormGrid(
            children: [
              AppDropdown<String?>(
                label: 'Client enregistré',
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
                      if (client != null) _clientName.text = client.name;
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
              AppDropdown<ProjectType>(
                label: 'Type de projet',
                icon: Icons.category_outlined,
                value: _type,
                items: [
                  for (final type in ProjectType.values)
                    DropdownMenuItem(value: type, child: Text(type.label)),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _type = value);
                },
              ),
              AppDropdown<ProjectStatus>(
                label: 'Statut',
                icon: Icons.swap_horiz_rounded,
                value: _status,
                items: [
                  for (final status in ProjectStatus.values)
                    DropdownMenuItem(value: status, child: Text(status.label)),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _status = value);
                },
              ),
              TextField(
                controller: _budget,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Budget *',
                  prefixIcon: const Icon(
                    Icons.request_quote_outlined,
                    size: 19,
                  ),
                  suffixText: settings.currencySymbol,
                ),
              ),
              TextField(
                controller: _assignedTo,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Assigné à',
                  prefixIcon: Icon(Icons.badge_outlined, size: 19),
                ),
              ),
              AppDateField(
                label: 'Date de début',
                value: _startDate,
                onChanged: (value) => setState(() => _startDate = value),
              ),
              AppDateField(
                label: 'Date de livraison',
                value: _deadline,
                onChanged: (value) => setState(() => _deadline = value),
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
          const SizedBox(height: 14),
          TextField(
            controller: _notes,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Notes internes',
              prefixIcon: Icon(Icons.sticky_note_2_outlined, size: 19),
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
