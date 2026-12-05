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

class AuditPage extends StatefulWidget {
  const AuditPage({super.key});

  @override
  State<AuditPage> createState() => _AuditPageState();
}

class _AuditPageState extends State<AuditPage> {
  final _search = TextEditingController();
  String _query = '';
  int _period = 2;
  String? _module;
  String? _userName;
  DateTime _customStart = startOfMonth(DateTime.now());
  DateTime _customEnd = DateTime.now();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  DateTime get _start {
    final now = DateTime.now();
    return switch (_period) {
      0 => startOfDay(now),
      1 => startOfDay(now.subtract(const Duration(days: 6))),
      2 => startOfMonth(now),
      3 => DateTime(now.year),
      _ => startOfDay(_customStart),
    };
  }

  DateTime get _end {
    final now = DateTime.now();
    return switch (_period) {
      0 => endOfDay(now),
      1 => endOfDay(now),
      2 => endOfMonth(now),
      3 => DateTime(now.year, 12, 31, 23, 59, 59, 999),
      _ => endOfDay(
        _customEnd.isBefore(_customStart) ? _customStart : _customEnd,
      ),
    };
  }

  List<AuditEntry> _filtered(AppStore store) {
    final start = _start;
    final end = _end;
    final query = _query.trim().toLowerCase();
    return store.sortedAudits.where((entry) {
      if (entry.date.isBefore(start) || entry.date.isAfter(end)) return false;
      if (_module != null && entry.module != _module) return false;
      if (_userName != null && entry.userName != _userName) return false;
      if (query.isEmpty) return true;
      return entry.action.toLowerCase().contains(query) ||
          entry.details.toLowerCase().contains(query) ||
          entry.module.toLowerCase().contains(query) ||
          entry.userName.toLowerCase().contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final entries = _filtered(store);
    final today = store.visibleAudits
        .where((entry) => isSameDay(entry.date, DateTime.now()))
        .length;
    final users = store.visibleAudits.map((entry) => entry.userName).toSet();
    final deletions = entries
        .where(
          (entry) =>
              entry.action.toLowerCase().contains('suppression') ||
              entry.action.toLowerCase().contains('annulation'),
        )
        .length;
    final modules =
        store.visibleAudits.map((entry) => entry.module).toSet().toList()
          ..sort();

    return AppPage(
      children: [
        PageHeader(
          title: 'Journal d’audit',
          subtitle: store.isAdmin
              ? 'Chaque action est horodatée et signée. Le journal est en lecture seule pour préserver la preuve.'
              : 'Vos actions personnelles, horodatées et signées. Le DG conserve la vue complète.',
          actions: [
            OutlinedButton.icon(
              onPressed: entries.isEmpty ? null : () => _copy(context, entries),
              icon: const Icon(Icons.copy_all_rounded, size: 18),
              label: const Text('Copier'),
            ),
            FilledButton.icon(
              onPressed: () => _print(context, entries),
              icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
              label: const Text('Exporter en PDF'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 220,
          children: [
            StatCard(
              label: 'Actions filtrées',
              value: '${entries.length}',
              icon: Icons.history_rounded,
              color: AppColors.primary,
              caption: 'Sur la période sélectionnée',
            ),
            StatCard(
              label: 'Actions aujourd’hui',
              value: '$today',
              icon: Icons.today_rounded,
              color: AppColors.teal,
              caption: '${users.length} utilisateur(s) enregistré(s)',
            ),
            StatCard(
              label: 'Suppressions / annulations',
              value: '$deletions',
              icon: Icons.gpp_maybe_rounded,
              color: deletions == 0 ? AppColors.green : AppColors.amber,
              caption: 'Opérations sensibles',
            ),
            StatCard(
              label: 'Dernière action',
              value: store.sortedAudits.isEmpty
                  ? '—'
                  : formatTime(store.sortedAudits.first.date),
              icon: Icons.schedule_rounded,
              color: AppColors.violet,
              caption: store.sortedAudits.isEmpty
                  ? 'Aucune activité'
                  : '${store.sortedAudits.first.userName} • ${store.sortedAudits.first.module}',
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
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      AppSearchField(
                        controller: _search,
                        width: constraints.maxWidth >= 920
                            ? 320
                            : constraints.maxWidth,
                        hint: 'Rechercher une action, un détail…',
                        onChanged: (value) => setState(() => _query = value),
                      ),
                      SizedBox(
                        width: 210,
                        child: AppDropdown<String?>(
                          label: 'Module',
                          icon: Icons.widgets_outlined,
                          value: _module,
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('Tous les modules'),
                            ),
                            for (final module in modules)
                              DropdownMenuItem<String?>(
                                value: module,
                                child: Text(module),
                              ),
                          ],
                          onChanged: (value) => setState(() => _module = value),
                        ),
                      ),
                      SizedBox(
                        width: 220,
                        child: AppDropdown<String?>(
                          label: 'Utilisateur',
                          icon: Icons.person_search_outlined,
                          value: _userName,
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('Tous les utilisateurs'),
                            ),
                            for (final user in users)
                              DropdownMenuItem<String?>(
                                value: user,
                                child: Text(user),
                              ),
                          ],
                          onChanged: (value) =>
                              setState(() => _userName = value),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var index = 0; index < 5; index++)
                    ChoiceChip(
                      label: Text(switch (index) {
                        0 => 'Aujourd’hui',
                        1 => '7 jours',
                        2 => 'Ce mois',
                        3 => 'Cette année',
                        _ => 'Personnalisé',
                      }),
                      selected: _period == index,
                      onSelected: (_) => setState(() => _period = index),
                    ),
                ],
              ),
              if (_period == 4) ...[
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
                    '${formatPeriod(_start, _end)} • ${entries.length} action(s) affichée(s) sur ${store.visibleAudits.length} conservée(s).',
                icon: Icons.filter_alt_outlined,
              ),
              const SizedBox(height: 12),
              if (entries.isEmpty)
                const EmptyState(
                  icon: Icons.history_toggle_off_rounded,
                  title: 'Aucune action',
                  message:
                      'Modifiez les filtres ou la période pour retrouver des événements.',
                )
              else
                for (var index = 0; index < entries.length; index++) ...[
                  if (index == 0 ||
                      !isSameDay(entries[index - 1].date, entries[index].date))
                    Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 4),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_rounded,
                            size: 12,
                            color: AppColors.slate,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            formatLongDate(entries[index].date),
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 10,
                                ),
                          ),
                        ],
                      ),
                    ),
                  _AuditRow(
                    entry: entries[index],
                    onTap: () => _showDetails(context, entries[index]),
                  ),
                ],
              if (entries.length > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    'Le PDF reprend jusqu’à 250 lignes ; le stockage local conserve les 3 000 dernières actions.',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 9,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _print(BuildContext context, List<AuditEntry> entries) async {
    if (entries.isEmpty) {
      showAppSnack(context, 'Aucune action à exporter.', error: true);
      return;
    }
    final store = context.read<AppStore>();
    try {
      await PdfService.printAuditReport(
        entries: entries,
        settings: store.settings,
        start: _start,
        end: _end,
      );
    } catch (error) {
      if (context.mounted) {
        showAppSnack(context, 'PDF impossible : $error', error: true);
      }
    }
  }

  Future<void> _copy(BuildContext context, List<AuditEntry> entries) async {
    final text = entries
        .map(
          (entry) =>
              '${formatDateTime(entry.date)} | ${entry.userName} | ${entry.module} | ${entry.action} | ${entry.details}',
        )
        .join('\n');
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    showAppSnack(
      context,
      '${entries.length} ligne(s) copiée(s) dans le presse-papiers.',
    );
  }

  void _showDetails(BuildContext context, AuditEntry entry) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AppDialog(
        title: entry.action,
        subtitle: '${entry.module} • ${formatDateTime(entry.date)}',
        maxWidth: 560,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Fermer'),
          ),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LabelValue(
              label: 'Utilisateur',
              value: entry.userName,
              icon: Icons.person_outline_rounded,
            ),
            const SizedBox(height: 10),
            LabelValue(
              label: 'Module',
              value: entry.module,
              icon: Icons.widgets_outlined,
            ),
            const SizedBox(height: 10),
            LabelValue(
              label: 'Horodatage',
              value: formatDateTime(entry.date),
              icon: Icons.schedule_rounded,
            ),
            const SizedBox(height: 10),
            LabelValue(
              label: 'Détails',
              value: entry.details.trim().isEmpty ? '—' : entry.details,
              icon: Icons.notes_rounded,
              maxLines: 10,
            ),
            const SizedBox(height: 12),
            InfoBanner(
              message:
                  'Entrée ${entry.id} — conservée localement pour la traçabilité.',
              icon: Icons.verified_user_outlined,
              color: AppColors.primary,
            ),
          ],
        ),
      ),
    );
  }
}

class _AuditRow extends StatelessWidget {
  const _AuditRow({required this.entry, required this.onTap});

  final AuditEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _moduleColor(entry.module);
    final sensitive =
        entry.action.toLowerCase().contains('suppression') ||
        entry.action.toLowerCase().contains('annulation');
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 46,
              child: Text(
                formatTime(entry.date),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Container(
              width: 7,
              height: 7,
              margin: const EdgeInsets.only(top: 4),
              decoration: BoxDecoration(
                color: sensitive ? AppColors.rose : color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          entry.action,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      StatusChip(
                        label: entry.module,
                        color: color,
                        dense: true,
                      ),
                      if (sensitive) ...[
                        const SizedBox(width: 5),
                        const Icon(
                          Icons.warning_amber_rounded,
                          size: 13,
                          color: AppColors.amber,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '${entry.userName} • ${entry.details.trim().isEmpty ? '—' : entry.details}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontSize: 9.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: theme.colorScheme.outline,
            ),
          ],
        ),
      ),
    );
  }
}

Color _moduleColor(String module) {
  final value = module.toLowerCase();
  if (value.contains('caisse') || value.contains('paiement')) {
    return AppColors.green;
  }
  if (value.contains('facture')) return AppColors.violet;
  if (value.contains('commande')) return AppColors.primary;
  if (value.contains('vente') || value.contains('stock')) return AppColors.teal;
  if (value.contains('formation')) return AppColors.cyan;
  if (value.contains('projet')) return AppColors.amber;
  if (value.contains('client')) return AppColors.blue;
  if (value.contains('personnel') || value.contains('authent')) {
    return AppColors.rose;
  }
  if (value.contains('param') || value.contains('syst')) {
    return AppColors.slate;
  }
  return AppColors.primary;
}
