import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../data/app_store.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';
import '../widgets/payment_dialog.dart';

class ClientsPage extends StatefulWidget {
  const ClientsPage({super.key});

  @override
  State<ClientsPage> createState() => _ClientsPageState();
}

class _ClientsPageState extends State<ClientsPage> {
  final _search = TextEditingController();
  String _query = '';
  ClientType? _type;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Client> _filtered(AppStore store) {
    final query = _query.trim().toLowerCase();
    return store.sortedClients.where((client) {
      if (_type != null && client.type != _type) return false;
      if (query.isEmpty) return true;
      return client.name.toLowerCase().contains(query) ||
          client.phone.toLowerCase().contains(query) ||
          client.email.toLowerCase().contains(query) ||
          client.address.toLowerCase().contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final clients = _filtered(store);
    final entreprises = store.clients
        .where(
          (client) =>
              client.type == ClientType.entreprise ||
              client.type == ClientType.ong ||
              client.type == ClientType.administration,
        )
        .length;
    final paymentsFromClients = store.payments
        .where((payment) => payment.sourceType == PaymentSource.divers)
        .fold<double>(0, (sum, payment) => sum + payment.amount);

    return AppPage(
      children: [
        PageHeader(
          title: 'Clients',
          subtitle:
              'Fichier central des particuliers, entreprises, ONG et administrations.',
          actions: [
            FilledButton.icon(
              onPressed: () => _openForm(context),
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
              label: const Text('Nouveau client'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 220,
          children: [
            StatCard(
              label: 'Clients enregistrés',
              value: '${store.clients.length}',
              icon: Icons.people_alt_rounded,
              color: AppColors.primary,
              caption: '$entreprises compte(s) professionnel(s)',
            ),
            StatCard(
              label: 'Créances clients',
              value: formatMoney(
                store.totalReceivables,
                symbol: store.settings.currencySymbol,
                decimals: store.settings.currency == 'USD' ? 2 : 0,
              ),
              icon: Icons.pending_actions_rounded,
              color: AppColors.rose,
              caption: 'Soldes restant à recouvrer',
            ),
            StatCard(
              label: 'Paiements divers',
              value: formatMoney(
                paymentsFromClients,
                symbol: store.settings.currencySymbol,
                decimals: store.settings.currency == 'USD' ? 2 : 0,
              ),
              icon: Icons.payments_rounded,
              color: AppColors.green,
              caption: 'Hors commandes et ventes',
            ),
            StatCard(
              label: 'Fidélité',
              value:
                  '${store.payments.map((payment) => payment.clientName).toSet().length}',
              icon: Icons.favorite_rounded,
              color: AppColors.violet,
              caption: 'Clients ayant déjà payé',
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
                  final search = AppSearchField(
                    controller: _search,
                    hint: 'Rechercher un client (nom, téléphone, e-mail)…',
                    onChanged: (value) => setState(() => _query = value),
                  );
                  final filter = AppDropdown<ClientType?>(
                    label: 'Type de client',
                    icon: Icons.filter_alt_rounded,
                    value: _type,
                    items: [
                      const DropdownMenuItem<ClientType?>(
                        value: null,
                        child: Text('Tous les types'),
                      ),
                      for (final type in ClientType.values)
                        DropdownMenuItem<ClientType?>(
                          value: type,
                          child: Text(type.label),
                        ),
                    ],
                    onChanged: (value) => setState(() => _type = value),
                  );
                  if (constraints.maxWidth >= 640) {
                    return Row(
                      children: [
                        search,
                        const SizedBox(width: 12),
                        SizedBox(width: 230, child: filter),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppSearchField(
                        controller: _search,
                        hint: 'Rechercher un client…',
                        width: double.infinity,
                        onChanged: (value) => setState(() => _query = value),
                      ),
                      const SizedBox(height: 10),
                      filter,
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              if (clients.isEmpty)
                const EmptyState(
                  icon: Icons.people_outline_rounded,
                  title: 'Aucun client trouvé',
                  message:
                      'Ajoutez votre premier client ou modifiez les critères de recherche.',
                )
              else ...[
                for (final client in clients)
                  _ClientRow(
                    client: client,
                    onDetails: () => _showDetails(context, client),
                    onEdit: () => _openForm(context, client: client),
                    onPay: () => _pay(context, client),
                    onDelete: () => _delete(context, client),
                  ),
                const SizedBox(height: 6),
                Text(
                  '${clients.length} client(s) affiché(s) sur ${store.clients.length}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openForm(BuildContext context, {Client? client}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ClientFormDialog(client: client),
    );
    if (!context.mounted || saved != true) return;
    showAppSnack(
      context,
      client == null ? 'Client ajouté avec succès.' : 'Client mis à jour.',
    );
  }

  Future<void> _pay(BuildContext context, Client client) async {
    final payment = await showPaymentDialog(
      context,
      sourceType: PaymentSource.divers,
      clientId: client.id,
      clientName: client.name,
      label: 'Paiement client — ${client.name}',
      balance: 0,
      freeAmount: true,
    );
    if (!context.mounted || payment == null) return;
    showPaymentRecorded(context, payment);
  }

  Future<void> _delete(BuildContext context, Client client) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer le client',
      message:
          'Supprimer définitivement « ${client.name} » ? Cette action est refusée '
          'si le client possède des commandes, ventes, inscriptions, projets ou paiements.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final store = context.read<AppStore>();
    final deleted = store.deleteClient(client.id);
    if (!context.mounted) return;
    showAppSnack(
      context,
      deleted
          ? 'Client supprimé.'
          : 'Suppression impossible : ce client possède déjà des activités enregistrées.',
      error: !deleted,
    );
  }

  void _showDetails(BuildContext context, Client client) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AppDialog(
        title: client.name,
        subtitle:
            '${client.type.label} • Client depuis ${formatDate(client.createdAt)}',
        maxWidth: 790,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Fermer'),
          ),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _openForm(context, client: client);
            },
            icon: const Icon(Icons.edit_rounded, size: 17),
            label: const Text('Modifier'),
          ),
          FilledButton.icon(
            onPressed: () async {
              final payment = await showPaymentDialog(
                dialogContext,
                sourceType: PaymentSource.divers,
                clientId: client.id,
                clientName: client.name,
                label: 'Paiement client — ${client.name}',
                balance: 0,
                freeAmount: true,
              );
              if (payment != null && dialogContext.mounted) {
                showPaymentRecorded(dialogContext, payment);
              }
            },
            icon: const Icon(Icons.payments_rounded, size: 17),
            label: const Text('Encaisser'),
          ),
        ],
        child: Consumer<AppStore>(
          builder: (context, store, _) {
            final orders =
                store.orders
                    .where((order) => order.clientId == client.id)
                    .toList()
                  ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
            final sales =
                store.sales.where((sale) => sale.clientId == client.id).toList()
                  ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
            final enrollments = store.enrollments
                .where((item) => item.clientId == client.id)
                .toList();
            final projects = store.projects
                .where((project) => project.clientId == client.id)
                .toList();
            final payments =
                store.payments
                    .where(
                      (payment) =>
                          payment.clientId == client.id ||
                          (payment.clientId == null &&
                              payment.clientName.toLowerCase() ==
                                  client.name.toLowerCase()),
                    )
                    .toList()
                  ..sort((a, b) => b.date.compareTo(a.date));

            var receivable = 0.0;
            for (final order in orders) {
              if (order.status == OrderStatus.annule) continue;
              final left =
                  order.total - store.paidFor(PaymentSource.commande, order.id);
              if (left > 0) receivable += left;
            }
            for (final enrollment in enrollments) {
              final left =
                  enrollment.fee -
                  store.paidFor(PaymentSource.formation, enrollment.id);
              if (left > 0) receivable += left;
            }
            for (final project in projects) {
              if (project.status == ProjectStatus.annule) continue;
              final left =
                  project.budget -
                  store.paidFor(PaymentSource.projet, project.id);
              if (left > 0) receivable += left;
            }
            final paid = payments.fold<double>(
              0,
              (sum, payment) => sum + payment.amount,
            );

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ResponsiveGrid(
                  minItemWidth: 150,
                  spacing: 10,
                  children: [
                    _MiniStat(
                      label: 'Total payé',
                      value: formatMoney(
                        paid,
                        symbol: store.settings.currencySymbol,
                        decimals: store.settings.currency == 'USD' ? 2 : 0,
                      ),
                      color: AppColors.green,
                    ),
                    _MiniStat(
                      label: 'Solde dû',
                      value: formatMoney(
                        receivable,
                        symbol: store.settings.currencySymbol,
                        decimals: store.settings.currency == 'USD' ? 2 : 0,
                      ),
                      color: receivable > 0 ? AppColors.rose : AppColors.teal,
                    ),
                    _MiniStat(
                      label: 'Commandes',
                      value: '${orders.length}',
                      color: AppColors.primary,
                    ),
                    _MiniStat(
                      label: 'Ventes',
                      value: '${sales.length}',
                      color: AppColors.violet,
                    ),
                    _MiniStat(
                      label: 'Inscriptions',
                      value: '${enrollments.length}',
                      color: AppColors.amber,
                    ),
                    _MiniStat(
                      label: 'Projets',
                      value: '${projects.length}',
                      color: AppColors.cyan,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LabelValue(
                            label: 'Téléphone',
                            value: emptyDash(client.phone),
                            icon: Icons.phone_rounded,
                          ),
                          const SizedBox(height: 10),
                          LabelValue(
                            label: 'E-mail',
                            value: emptyDash(client.email),
                            icon: Icons.mail_outline_rounded,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LabelValue(
                            label: 'Adresse',
                            value: emptyDash(client.address),
                            icon: Icons.location_on_outlined,
                          ),
                          const SizedBox(height: 10),
                          LabelValue(
                            label: 'Notes',
                            value: emptyDash(client.notes),
                            icon: Icons.notes_rounded,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const SectionTitle(
                  title: 'Dernières activités',
                  subtitle: 'Commandes, ventes et projets du client',
                ),
                const SizedBox(height: 8),
                if (orders.isEmpty && sales.isEmpty && projects.isEmpty)
                  const EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'Aucune activité',
                    message:
                        'Les futures commandes et ventes de ce client apparaîtront ici.',
                  )
                else ...[
                  for (final order in orders.take(4))
                    _ActivityLine(
                      icon: Icons.receipt_long_rounded,
                      color: orderStatusColor(order.status),
                      title: '${order.number} • ${order.status.label}',
                      subtitle: formatDate(order.createdAt),
                      amount: order.total,
                    ),
                  for (final sale in sales.take(4))
                    _ActivityLine(
                      icon: Icons.point_of_sale_rounded,
                      color: sale.cancelled ? AppColors.rose : AppColors.teal,
                      title: '${sale.number} • Vente',
                      subtitle: formatDate(sale.createdAt),
                      amount: sale.total,
                    ),
                  for (final project in projects.take(4))
                    _ActivityLine(
                      icon: Icons.rocket_launch_rounded,
                      color: projectStatusColor(project.status),
                      title: '${project.name} • ${project.status.label}',
                      subtitle: formatDate(project.createdAt),
                      amount: project.budget,
                    ),
                ],
                if (payments.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const SectionTitle(
                    title: 'Paiements récents',
                    subtitle: 'Tous les encaissements rattachés au client',
                  ),
                  const SizedBox(height: 6),
                  for (final payment in payments.take(6))
                    _ActivityLine(
                      icon: Icons.payments_rounded,
                      color: paymentMethodColor(payment.method),
                      title:
                          '${payment.number} • ${payment.method.label} • ${payment.sourceType.label}',
                      subtitle: formatDateTime(payment.date),
                      amount: payment.amount,
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ClientRow extends StatelessWidget {
  const _ClientRow({
    required this.client,
    required this.onDetails,
    required this.onEdit,
    required this.onPay,
    required this.onDelete,
  });

  final Client client;
  final VoidCallback onDetails;
  final VoidCallback onEdit;
  final VoidCallback onPay;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final theme = Theme.of(context);
    final activity =
        store.orders.where((order) => order.clientId == client.id).length +
        store.sales.where((sale) => sale.clientId == client.id).length +
        store.enrollments.where((item) => item.clientId == client.id).length +
        store.projects.where((project) => project.clientId == client.id).length;
    final paid = store.payments
        .where(
          (payment) =>
              payment.clientId == client.id ||
              (payment.clientId == null &&
                  payment.clientName.toLowerCase() ==
                      client.name.toLowerCase()),
        )
        .fold<double>(0, (sum, payment) => sum + payment.amount);

    return InkWell(
      borderRadius: BorderRadius.circular(13),
      onTap: onDetails,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            InitialsAvatar(
              name: client.name,
              color: _colorFor(client.type),
              size: 42,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    client.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (client.phone.trim().isNotEmpty) client.phone,
                      if (client.email.trim().isNotEmpty) client.email,
                      if (client.phone.isEmpty && client.email.isEmpty)
                        client.address.trim().isEmpty
                            ? 'Aucun contact'
                            : client.address,
                    ].join(' • '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (MediaQuery.sizeOf(context).width >= 720) ...[
              StatusChip(
                label: client.type.label,
                color: _colorFor(client.type),
                dense: true,
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 110,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$activity activité${activity > 1 ? 's' : ''}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      formatMoney(
                        paid,
                        symbol: store.settings.currencySymbol,
                        decimals: store.settings.currency == 'USD' ? 2 : 0,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.green,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            PopupMenuButton<String>(
              tooltip: 'Actions',
              onSelected: (value) {
                switch (value) {
                  case 'details':
                    onDetails();
                  case 'edit':
                    onEdit();
                  case 'pay':
                    onPay();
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
                    title: Text('Voir la fiche'),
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
                  value: 'pay',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.payments_outlined, size: 18),
                    title: Text('Encaisser'),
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

Color _colorFor(ClientType type) => switch (type) {
  ClientType.particulier => AppColors.primary,
  ClientType.entreprise => AppColors.violet,
  ClientType.ong => AppColors.teal,
  ClientType.administration => AppColors.amber,
};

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
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 9.5,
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

class _ActivityLine extends StatelessWidget {
  const _ActivityLine({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.amount,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final double amount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 15, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  subtitle,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 9.5,
                  ),
                ),
              ],
            ),
          ),
          MoneyText(
            amount,
            compact: true,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ClientFormDialog extends StatefulWidget {
  const _ClientFormDialog({this.client});

  final Client? client;

  @override
  State<_ClientFormDialog> createState() => _ClientFormDialogState();
}

class _ClientFormDialogState extends State<_ClientFormDialog> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late final TextEditingController _address;
  late final TextEditingController _notes;
  late ClientType _type;
  String? _error;

  @override
  void initState() {
    super.initState();
    final client = widget.client;
    _name = TextEditingController(text: client?.name ?? '');
    _phone = TextEditingController(text: client?.phone ?? '');
    _email = TextEditingController(text: client?.email ?? '');
    _address = TextEditingController(text: client?.address ?? '');
    _notes = TextEditingController(text: client?.notes ?? '');
    _type = client?.type ?? ClientType.particulier;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _address.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    final store = context.read<AppStore>();
    try {
      if (widget.client == null) {
        store.addClient(
          name: _name.text,
          phone: _phone.text,
          email: _email.text,
          address: _address.text,
          type: _type,
          notes: _notes.text,
        );
      } else {
        final existing = widget.client!;
        store.updateClient(
          Client(
            id: existing.id,
            name: _name.text.trim(),
            phone: _phone.text.trim(),
            email: _email.text.trim(),
            address: _address.text.trim(),
            type: _type,
            notes: _notes.text.trim(),
            createdAt: existing.createdAt,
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
    return AppDialog(
      title: widget.client == null ? 'Nouveau client' : 'Modifier le client',
      subtitle: 'Les coordonnées facilitent les relances et la facturation.',
      maxWidth: 680,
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
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nom complet / raison sociale *',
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
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'E-mail',
                  prefixIcon: Icon(Icons.mail_outline_rounded, size: 19),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FormGrid(
            children: [
              AppDropdown<ClientType>(
                label: 'Type de client',
                icon: Icons.badge_outlined,
                value: _type,
                items: [
                  for (final type in ClientType.values)
                    DropdownMenuItem(value: type, child: Text(type.label)),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _type = value);
                },
              ),
              TextField(
                controller: _address,
                decoration: const InputDecoration(
                  labelText: 'Adresse',
                  prefixIcon: Icon(Icons.location_on_outlined, size: 19),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _notes,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Notes internes',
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
