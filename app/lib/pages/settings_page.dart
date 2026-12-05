import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../data/app_store.dart';
import '../data/cloud_sync.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _companyName;
  late final TextEditingController _slogan;
  late final TextEditingController _address;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late final TextEditingController _website;
  late final TextEditingController _taxId;
  late final TextEditingController _footerNote;
  late final TextEditingController _exchangeRate;
  bool _cloudBusy = false;

  @override
  void initState() {
    super.initState();
    final settings = context.read<AppStore>().settings;
    _companyName = TextEditingController(text: settings.companyName);
    _slogan = TextEditingController(text: settings.slogan);
    _address = TextEditingController(text: settings.address);
    _phone = TextEditingController(text: settings.phone);
    _email = TextEditingController(text: settings.email);
    _website = TextEditingController(text: settings.website);
    _taxId = TextEditingController(text: settings.taxId);
    _footerNote = TextEditingController(text: settings.footerNote);
    _exchangeRate = TextEditingController(
      text: settings.exchangeRate.toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _companyName.dispose();
    _slogan.dispose();
    _address.dispose();
    _phone.dispose();
    _email.dispose();
    _website.dispose();
    _taxId.dispose();
    _footerNote.dispose();
    _exchangeRate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final cloud = context.watch<CloudSync>();
    final settings = store.settings;
    final theme = Theme.of(context);
    final records =
        store.clients.length +
        store.services.length +
        store.products.length +
        store.orders.length +
        store.sales.length +
        store.enrollments.length +
        store.projects.length +
        store.invoices.length +
        store.payments.length +
        store.expenses.length;

    return AppPage(
      children: [
        PageHeader(
          title: 'Paramètres',
          subtitle:
              'Identité de l’entreprise, devise, apparence et sauvegarde des données.',
          actions: [
            FilledButton.icon(
              onPressed: () => _saveCompany(context),
              icon: const Icon(Icons.save_rounded, size: 18),
              label: const Text('Enregistrer l’entreprise'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 220,
          children: [
            StatCard(
              label: 'Entreprise',
              value: settings.companyName,
              icon: Icons.business_rounded,
              color: AppColors.primary,
              caption: settings.slogan.trim().isEmpty
                  ? 'Slogan non défini'
                  : settings.slogan,
            ),
            StatCard(
              label: 'Devise',
              value: '${settings.currency} (${settings.currencySymbol})',
              icon: Icons.currency_exchange_rounded,
              color: AppColors.teal,
              caption:
                  '1 USD = ${formatNumber(settings.safeExchangeRate)} ${settings.currency == 'USD' ? 'USD' : 'FC'}',
            ),
            StatCard(
              label: 'Données gérées',
              value: formatNumber(records.toDouble()),
              icon: Icons.dataset_rounded,
              color: AppColors.violet,
              caption: '${store.audits.length} action(s) au journal',
            ),
            StatCard(
              label: 'Thème',
              value: switch (settings.themeMode) {
                'light' => 'Clair',
                'dark' => 'Sombre',
                _ => 'Système',
              },
              icon: Icons.palette_rounded,
              color: AppColors.amber,
              caption: 'Apparence de l’interface',
            ),
          ],
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionTitle(
                title: 'Identité de l’entreprise',
                subtitle:
                    'Ces informations apparaissent sur les documents imprimés.',
              ),
              const SizedBox(height: 14),
              FormGrid(
                children: [
                  TextField(
                    controller: _companyName,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nom de l’entreprise *',
                      prefixIcon: Icon(Icons.business_outlined, size: 19),
                    ),
                  ),
                  TextField(
                    controller: _slogan,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Slogan',
                      prefixIcon: Icon(Icons.campaign_outlined, size: 19),
                    ),
                  ),
                  TextField(
                    controller: _address,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Adresse',
                      prefixIcon: Icon(Icons.location_on_outlined, size: 19),
                    ),
                  ),
                  TextField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Téléphone',
                      prefixIcon: Icon(Icons.phone_outlined, size: 19),
                    ),
                  ),
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'E-mail',
                      prefixIcon: Icon(Icons.mail_outline_rounded, size: 19),
                    ),
                  ),
                  TextField(
                    controller: _website,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Site web',
                      prefixIcon: Icon(Icons.language_rounded, size: 19),
                    ),
                  ),
                  TextField(
                    controller: _taxId,
                    decoration: const InputDecoration(
                      labelText: 'Identifiant fiscal / RCCM',
                      prefixIcon: Icon(Icons.badge_outlined, size: 19),
                    ),
                  ),
                  TextField(
                    controller: _footerNote,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Note de pied de page',
                      prefixIcon: Icon(Icons.sticky_note_2_outlined, size: 19),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: () => _saveCompany(context),
                  icon: const Icon(Icons.save_rounded, size: 18),
                  label: const Text('Enregistrer'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 340,
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionTitle(
                    title: 'Devise & facturation',
                    subtitle:
                        'Devise principale et taux utilisé pour l’équivalent secondaire.',
                  ),
                  const SizedBox(height: 14),
                  AppDropdown<String>(
                    label: 'Devise principale',
                    icon: Icons.currency_exchange_rounded,
                    value: settings.currency,
                    items: const [
                      DropdownMenuItem(
                        value: 'CDF',
                        child: Text('CDF — Franc congolais'),
                      ),
                      DropdownMenuItem(
                        value: 'USD',
                        child: Text('USD — Dollar américain'),
                      ),
                      DropdownMenuItem(value: 'EUR', child: Text('EUR — Euro')),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      store.updateSettings(settings.copyWith(currency: value));
                      showAppSnack(context, 'Devise mise à jour.');
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _exchangeRate,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Taux de change (1 USD en FC)',
                      prefixIcon: Icon(Icons.swap_horiz_rounded, size: 19),
                      helperText:
                          'Utilisé pour l’équivalent secondaire affiché sur les écrans et documents.',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: () => _saveExchangeRate(context),
                      icon: const Icon(Icons.save_rounded, size: 17),
                      label: const Text('Mettre à jour le taux'),
                    ),
                  ),
                  const Divider(height: 24),
                  InfoBanner(
                    message:
                        'Exemple : ${formatMoney(100000, symbol: settings.currencySymbol)} ≈ ${formatMoney(settings.currency == 'USD' ? 100000 : settings.toSecondary(100000), symbol: settings.secondarySymbol)} ${settings.secondaryCurrency}.',
                    icon: Icons.calculate_outlined,
                    color: AppColors.teal,
                  ),
                ],
              ),
            ),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionTitle(
                    title: 'Apparence',
                    subtitle: 'Choisissez le thème de travail.',
                  ),
                  const SizedBox(height: 12),
                  for (final option in const [
                    ('system', 'Système', Icons.brightness_auto_rounded),
                    ('light', 'Clair', Icons.light_mode_rounded),
                    ('dark', 'Sombre', Icons.dark_mode_rounded),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          store.setThemeMode(option.$1);
                          showAppSnack(context, 'Thème appliqué.');
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: settings.themeMode == option.$1
                                ? AppColors.primary.withValues(alpha: 0.07)
                                : theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: settings.themeMode == option.$1
                                  ? AppColors.primary.withValues(alpha: 0.45)
                                  : theme.colorScheme.outlineVariant.withValues(
                                      alpha: 0.6,
                                    ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                option.$3,
                                size: 18,
                                color: settings.themeMode == option.$1
                                    ? AppColors.primary
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  option.$2,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (settings.themeMode == option.$1)
                                const Icon(
                                  Icons.check_circle_rounded,
                                  size: 18,
                                  color: AppColors.primary,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 4),
                  InfoBanner(
                    message:
                        'L’interface s’adapte automatiquement aux téléphones, tablettes et écrans de bureau.',
                    icon: Icons.devices_rounded,
                    color: AppColors.violet,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionTitle(
                title: 'Données & sauvegarde',
                subtitle:
                    'Les données sont conservées localement et peuvent être synchronisées avec Supabase.',
              ),
              const SizedBox(height: 14),
              ResponsiveGrid(
                minItemWidth: 220,
                spacing: 12,
                children: [
                  _DataTile(
                    icon: Icons.school_rounded,
                    color: AppColors.violet,
                    title: 'Démonstration',
                    subtitle: store.settings.demoLoaded
                        ? 'Jeu de démonstration déjà chargé'
                        : 'Clients, commandes, ventes et projets d’exemple',
                    action: OutlinedButton(
                      onPressed: store.settings.demoLoaded
                          ? null
                          : () => _loadDemo(context),
                      child: Text(
                        store.settings.demoLoaded ? 'Chargée' : 'Charger',
                      ),
                    ),
                  ),
                  _DataTile(
                    icon: Icons.download_rounded,
                    color: AppColors.primary,
                    title: 'Exporter la sauvegarde',
                    subtitle: 'Copier une sauvegarde JSON complète',
                    action: OutlinedButton(
                      onPressed: () => _exportBackup(context),
                      child: const Text('Exporter'),
                    ),
                  ),
                  _DataTile(
                    icon: Icons.upload_rounded,
                    color: AppColors.teal,
                    title: 'Restaurer une sauvegarde',
                    subtitle: 'Remplacer les données par un fichier JSON',
                    action: OutlinedButton(
                      onPressed: () => _importBackup(context),
                      child: const Text('Importer'),
                    ),
                  ),
                ],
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
                title: 'Base de données Supabase',
                subtitle:
                    'Synchronisation cloud protégée par Supabase Auth et les règles RLS.',
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: _cloudColor(cloud).withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _cloudIcon(cloud),
                      color: _cloudColor(cloud),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cloud.statusLabel,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          cloud.isAuthenticated
                              ? 'Compte : ${cloud.currentEmail ?? '—'}'
                              : 'Le logiciel fonctionne en local. Connectez un compte Supabase pour synchroniser plusieurs appareils.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        if (store.lastCloudSync != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            'Dernière synchronisation : ${formatDateTime(store.lastCloudSync!)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        if (cloud.lastError != null) ...[
                          const SizedBox(height: 5),
                          Text(
                            cloud.lastError!,
                            style: const TextStyle(
                              color: AppColors.rose,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (cloud.isAuthenticated)
                    FilledButton.icon(
                      onPressed: _cloudBusy ? null : () => _syncCloud(context),
                      icon: const Icon(Icons.sync_rounded, size: 18),
                      label: const Text('Synchroniser maintenant'),
                    ),
                  if (!cloud.isAuthenticated)
                    FilledButton.icon(
                      onPressed: _cloudBusy
                          ? null
                          : () => _connectCloud(context),
                      icon: const Icon(Icons.cloud_upload_rounded, size: 18),
                      label: const Text('Connecter'),
                    ),
                  if (cloud.isAuthenticated)
                    OutlinedButton.icon(
                      onPressed: _cloudBusy
                          ? null
                          : () => _disconnectCloud(context),
                      icon: const Icon(Icons.cloud_off_rounded, size: 18),
                      label: const Text('Déconnecter'),
                    ),
                  if (_cloudBusy)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              InfoBanner(
                message:
                    'Les comptes cloud utilisent l’adresse <identifiant>@visionx.app (ex. dg@visionx.app). Le script supabase/setup.sql crée les comptes et protège les données.',
                icon: Icons.lock_outline_rounded,
                color: AppColors.primary,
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
                title: 'Zone sensible',
                subtitle:
                    'Ces opérations sont irréversibles et tracées dans le journal.',
              ),
              const SizedBox(height: 12),
              InfoBanner(
                message:
                    'La réinitialisation des opérations conserve les comptes, les prestations et les produits. La réinitialisation totale restaure les comptes et le catalogue d’origine.',
                icon: Icons.warning_amber_rounded,
                color: AppColors.amber,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _resetOperations(context),
                    icon: const Icon(
                      Icons.cleaning_services_outlined,
                      size: 18,
                    ),
                    label: const Text('Réinitialiser les opérations'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.amber,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _factoryReset(context),
                    icon: const Icon(Icons.restart_alt_rounded, size: 18),
                    label: const Text('Réinitialisation totale'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.rose,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.info_outline_rounded,
                  color: AppColors.primary,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'VisionX • version 1.0.0',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Imprimerie, formations et solutions digitales — ${settings.address.isEmpty ? 'Kinshasa, RDC' : settings.address}. '
                      'Application de gestion locale avec journal d’audit intégré.',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 9.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _saveCompany(BuildContext context) {
    if (_companyName.text.trim().isEmpty) {
      showAppSnack(
        context,
        'Le nom de l’entreprise est obligatoire.',
        error: true,
      );
      return;
    }
    final store = context.read<AppStore>();
    store.updateSettings(
      store.settings.copyWith(
        companyName: _companyName.text.trim(),
        slogan: _slogan.text.trim(),
        address: _address.text.trim(),
        phone: _phone.text.trim(),
        email: _email.text.trim(),
        website: _website.text.trim(),
        taxId: _taxId.text.trim(),
        footerNote: _footerNote.text.trim(),
      ),
    );
    showAppSnack(context, 'Informations de l’entreprise enregistrées.');
  }

  void _saveExchangeRate(BuildContext context) {
    final store = context.read<AppStore>();
    final rate = parseAmount(_exchangeRate.text);
    if (rate == null || rate <= 0) {
      showAppSnack(context, 'Indiquez un taux de change valide.', error: true);
      return;
    }
    store.updateSettings(store.settings.copyWith(exchangeRate: rate));
    showAppSnack(context, 'Taux de change mis à jour.');
  }

  Future<void> _loadDemo(BuildContext context) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Charger la démonstration',
      message:
          'VisionX va ajouter des clients, commandes, ventes, paiements, formations, projet et dépenses d’exemple. Vos comptes et votre catalogue restent inchangés.',
      confirmLabel: 'Charger',
      destructive: false,
    );
    if (!confirmed || !context.mounted) return;
    final loaded = context.read<AppStore>().loadDemoData();
    if (!context.mounted) return;
    showAppSnack(
      context,
      loaded
          ? 'Données de démonstration chargées.'
          : 'La démonstration a déjà été chargée.',
    );
  }

  Future<void> _exportBackup(BuildContext context) async {
    final store = context.read<AppStore>();
    final raw = store.exportBackup();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AppDialog(
        title: 'Sauvegarde VisionX',
        subtitle:
            '${(raw.length / 1024).toStringAsFixed(1)} Ko • ${store.settings.companyName}',
        maxWidth: 760,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Fermer'),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: raw));
              if (!dialogContext.mounted) return;
              showAppSnack(
                dialogContext,
                'Sauvegarde copiée dans le presse-papiers.',
              );
            },
            icon: const Icon(Icons.copy_all_rounded, size: 18),
            label: const Text('Copier le JSON'),
          ),
        ],
        child: Container(
          height: 330,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(
              context,
            ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(12),
          ),
          child: SingleChildScrollView(
            child: SelectableText(
              raw,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 10),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _importBackup(BuildContext context) async {
    final imported = await showDialog<bool>(
      context: context,
      builder: (_) => const _ImportDialog(),
    );
    if (!context.mounted || imported != true) return;
    showAppSnack(
      context,
      'Sauvegarde restaurée. Reconnectez-vous avec un compte de la sauvegarde.',
    );
  }

  Future<void> _resetOperations(BuildContext context) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Réinitialiser les opérations',
      message:
          'Clients, commandes, ventes, paiements, dépenses, inscriptions, projets, factures et clôtures seront supprimés. Les comptes, prestations et produits sont conservés.',
      confirmLabel: 'Réinitialiser',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    context.read<AppStore>().resetOperations();
    showAppSnack(context, 'Opérations réinitialisées.');
  }

  Future<void> _factoryReset(BuildContext context) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Réinitialisation totale',
      message:
          'Toutes les données seront remplacées par le contenu d’origine : comptes de l’équipe, catalogue, produits et paramètres par défaut. Cette action est irréversible.',
      confirmLabel: 'Tout réinitialiser',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    await context.read<AppStore>().factoryReset();
  }

  IconData _cloudIcon(CloudSync cloud) => switch (cloud.state) {
    CloudState.online => Icons.cloud_done_rounded,
    CloudState.connecting => Icons.cloud_sync_rounded,
    CloudState.error => Icons.cloud_off_rounded,
    CloudState.disabled => Icons.cloud_off_rounded,
    CloudState.offline => Icons.cloud_queue_rounded,
  };

  Color _cloudColor(CloudSync cloud) => switch (cloud.state) {
    CloudState.online => AppColors.teal,
    CloudState.connecting => AppColors.amber,
    CloudState.error => AppColors.rose,
    CloudState.disabled => AppColors.slate,
    CloudState.offline => AppColors.blue,
  };

  Future<void> _syncCloud(BuildContext context) async {
    final store = context.read<AppStore>();
    setState(() => _cloudBusy = true);
    await store.syncCloudNow();
    if (!context.mounted) return;
    setState(() => _cloudBusy = false);
    final error = store.lastCloudError;
    showAppSnack(
      context,
      error == null
          ? 'Synchronisation terminée.'
          : 'Synchronisation impossible : $error',
      error: error != null,
    );
  }

  Future<void> _disconnectCloud(BuildContext context) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Déconnecter le cloud',
      message:
          'Les données restent sur cet appareil. La synchronisation automatique sera arrêtée jusqu’à la prochaine connexion.',
      confirmLabel: 'Déconnecter',
      destructive: false,
    );
    if (!confirmed || !context.mounted) return;
    setState(() => _cloudBusy = true);
    await context.read<AppStore>().disconnectCloud();
    if (!context.mounted) return;
    setState(() => _cloudBusy = false);
    showAppSnack(context, 'Cloud déconnecté. Mode local actif.');
  }

  Future<void> _connectCloud(BuildContext context) async {
    final store = context.read<AppStore>();
    final emailController = TextEditingController(
      text: store.cloudSuggestedEmail,
    );
    final passwordController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final result = await showDialog<({String email, String password})>(
      context: context,
      builder: (dialogContext) => AppDialog(
        title: 'Connecter Supabase',
        subtitle:
            'Utilisez un compte cloud créé par le script supabase/setup.sql. La session sera mémorisée sur cet appareil.',
        maxWidth: 540,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Annuler'),
          ),
          FilledButton.icon(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop((
                  email: emailController.text.trim(),
                  password: passwordController.text,
                ));
              }
            },
            icon: const Icon(Icons.cloud_upload_rounded, size: 18),
            label: const Text('Se connecter'),
          ),
        ],
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email Supabase *',
                  prefixIcon: Icon(Icons.alternate_email_rounded),
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty || !text.contains('@')) {
                    return 'Indiquez l’email du compte Supabase.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Mot de passe *',
                  prefixIcon: Icon(Icons.lock_outline_rounded),
                ),
                validator: (value) =>
                    (value ?? '').isEmpty ? 'Indiquez le mot de passe.' : null,
              ),
              const SizedBox(height: 12),
              const InfoBanner(
                message:
                    'Comptes par défaut : dg, caisse, travaux, secretariat, communication — email <identifiant>@visionx.app. Modifiez les mots de passe après la première connexion.',
                icon: Icons.info_outline_rounded,
                color: AppColors.primary,
              ),
            ],
          ),
        ),
      ),
    );
    emailController.dispose();
    passwordController.dispose();
    if (result == null || !mounted) return;
    setState(() => _cloudBusy = true);
    final ok = await store.connectCloud(result.email, result.password);
    if (!context.mounted) return;
    setState(() => _cloudBusy = false);
    showAppSnack(
      context,
      ok
          ? 'Cloud connecté et données synchronisées.'
          : (CloudSync.instance.lastError ?? 'Connexion Supabase impossible.'),
      error: !ok,
    );
  }
}

class _DataTile extends StatelessWidget {
  const _DataTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.action,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontSize: 9.5,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 9),
          Align(alignment: Alignment.centerRight, child: action),
        ],
      ),
    );
  }
}

class _ImportDialog extends StatefulWidget {
  const _ImportDialog();

  @override
  State<_ImportDialog> createState() => _ImportDialogState();
}

class _ImportDialogState extends State<_ImportDialog> {
  final _controller = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    final raw = _controller.text.trim();
    if (raw.isEmpty) {
      setState(() => _error = 'Collez le contenu JSON de la sauvegarde.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AppStore>().importBackup(raw);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on FormatException catch (error) {
      setState(() {
        _busy = false;
        _error = error.message;
      });
    } catch (error) {
      setState(() {
        _busy = false;
        _error = 'Restauration impossible : $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: 'Restaurer une sauvegarde',
      subtitle:
          'Collez le JSON exporté depuis VisionX. Les données actuelles seront remplacées et la session sera fermée.',
      maxWidth: 720,
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Annuler'),
        ),
        FilledButton.icon(
          onPressed: _busy ? null : _import,
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.upload_rounded, size: 18),
          label: const Text('Restaurer'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _controller,
            maxLines: 12,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
            decoration: const InputDecoration(
              labelText: 'Contenu JSON *',
              alignLabelWithHint: true,
              hintText: '{"app":"VisionX","version":1,"data":{...}}',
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
