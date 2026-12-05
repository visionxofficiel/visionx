import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../data/app_store.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';

class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key});

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  final _search = TextEditingController();
  String _query = '';
  int _tab = 0;
  ServiceCategory? _serviceCategory;
  ProductCategory? _productCategory;
  bool _showArchived = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final query = _query.trim().toLowerCase();
    final services = store.sortedServices.where((service) {
      if (!_showArchived && !service.active) return false;
      if (_serviceCategory != null && service.category != _serviceCategory) {
        return false;
      }
      if (query.isEmpty) return true;
      return service.name.toLowerCase().contains(query) ||
          service.description.toLowerCase().contains(query) ||
          service.category.label.toLowerCase().contains(query);
    }).toList();
    final products = store.sortedProducts.where((product) {
      if (!_showArchived && !product.active) return false;
      if (_productCategory != null && product.category != _productCategory) {
        return false;
      }
      if (query.isEmpty) return true;
      return product.name.toLowerCase().contains(query) ||
          product.category.label.toLowerCase().contains(query) ||
          product.unit.toLowerCase().contains(query);
    }).toList();
    final moves = store.stockMoves.where((move) {
      if (query.isEmpty) return true;
      return move.productName.toLowerCase().contains(query) ||
          move.type.toLowerCase().contains(query) ||
          move.reason.toLowerCase().contains(query) ||
          move.userName.toLowerCase().contains(query);
    }).toList();
    final stockValue = store.products
        .where((product) => product.active)
        .fold<double>(0, (sum, product) => sum + product.stock * product.price);
    final stockCost = store.products
        .where((product) => product.active)
        .fold<double>(
          0,
          (sum, product) => sum + product.stock * product.purchasePrice,
        );

    String money(double value) => formatMoney(
      value,
      symbol: store.settings.currencySymbol,
      decimals: store.settings.currency == 'USD' ? 2 : 0,
    );

    return AppPage(
      children: [
        PageHeader(
          title: 'Catalogue & stock',
          subtitle:
              'Prestations vendues au comptoir, produits informatiques et mouvements de stock.',
          actions: [
            FilledButton.icon(
              onPressed: () {
                if (_tab == 0) {
                  _openServiceForm(context);
                } else if (_tab == 1) {
                  _openProductForm(context);
                } else {
                  _openStockMove(context);
                }
              },
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(
                _tab == 0
                    ? 'Nouvelle prestation'
                    : _tab == 1
                    ? 'Nouveau produit'
                    : 'Mouvement de stock',
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 220,
          children: [
            StatCard(
              label: 'Prestations actives',
              value:
                  '${store.services.where((service) => service.active).length}',
              icon: Icons.design_services_rounded,
              color: AppColors.primary,
              caption: '${store.services.length} prestation(s) au total',
            ),
            StatCard(
              label: 'Produits actifs',
              value:
                  '${store.products.where((product) => product.active).length}',
              icon: Icons.inventory_2_rounded,
              color: AppColors.teal,
              caption: '${store.products.length} référence(s)',
            ),
            StatCard(
              label: 'Valeur du stock',
              value: money(stockValue),
              icon: Icons.warehouse_rounded,
              color: AppColors.violet,
              caption: 'Coût : ${money(stockCost)}',
            ),
            StatCard(
              label: 'Alertes de stock',
              value: '${store.lowStockProducts.length}',
              icon: Icons.warning_amber_rounded,
              color: store.lowStockProducts.isEmpty
                  ? AppColors.green
                  : AppColors.rose,
              caption: 'Produits au seuil d’alerte',
            ),
          ],
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PillTabs(
                labels: const ['Prestations', 'Produits', 'Mouvements'],
                selected: _tab,
                onChanged: (index) => setState(() {
                  _tab = index;
                  _query = '';
                  _search.clear();
                }),
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, constraints) {
                  final filters = <Widget>[
                    AppSearchField(
                      controller: _search,
                      width: constraints.maxWidth >= 760
                          ? 330
                          : double.infinity,
                      hint: _tab == 2
                          ? 'Rechercher un mouvement…'
                          : 'Rechercher dans le catalogue…',
                      onChanged: (value) => setState(() => _query = value),
                    ),
                    if (_tab == 0)
                      SizedBox(
                        width: 210,
                        child: AppDropdown<ServiceCategory?>(
                          label: 'Catégorie',
                          icon: Icons.category_outlined,
                          value: _serviceCategory,
                          items: [
                            const DropdownMenuItem<ServiceCategory?>(
                              value: null,
                              child: Text('Toutes catégories'),
                            ),
                            for (final category in ServiceCategory.values)
                              DropdownMenuItem<ServiceCategory?>(
                                value: category,
                                child: Text(category.label),
                              ),
                          ],
                          onChanged: (value) =>
                              setState(() => _serviceCategory = value),
                        ),
                      ),
                    if (_tab == 1)
                      SizedBox(
                        width: 210,
                        child: AppDropdown<ProductCategory?>(
                          label: 'Catégorie',
                          icon: Icons.category_outlined,
                          value: _productCategory,
                          items: [
                            const DropdownMenuItem<ProductCategory?>(
                              value: null,
                              child: Text('Toutes catégories'),
                            ),
                            for (final category in ProductCategory.values)
                              DropdownMenuItem<ProductCategory?>(
                                value: category,
                                child: Text(category.label),
                              ),
                          ],
                          onChanged: (value) =>
                              setState(() => _productCategory = value),
                        ),
                      ),
                    if (_tab != 2)
                      FilterChip(
                        label: const Text('Voir les archives'),
                        selected: _showArchived,
                        onSelected: (value) =>
                            setState(() => _showArchived = value),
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
              const SizedBox(height: 14),
              if (_tab == 0)
                _servicesList(store, services)
              else if (_tab == 1)
                _productsList(store, products)
              else
                _movesList(store, moves),
            ],
          ),
        ),
      ],
    );
  }

  Widget _servicesList(AppStore store, List<ServiceItem> services) {
    if (services.isEmpty) {
      return const EmptyState(
        icon: Icons.design_services_outlined,
        title: 'Aucune prestation',
        message: 'Ajoutez les prestations proposées par VisionX.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final service in services)
          _ServiceRow(
            service: service,
            onEdit: () => _openServiceForm(context, service: service),
            onToggle: () => store.setServiceActive(service.id, !service.active),
            onDelete: () => _deleteService(context, service),
          ),
        const SizedBox(height: 6),
        Text(
          '${services.length} prestation(s) affichée(s)',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _productsList(AppStore store, List<Product> products) {
    if (products.isEmpty) {
      return const EmptyState(
        icon: Icons.inventory_2_outlined,
        title: 'Aucun produit',
        message: 'Ajoutez les ordinateurs et accessoires proposés à la vente.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final product in products)
          _ProductRow(
            product: product,
            onEdit: () => _openProductForm(context, product: product),
            onMove: () => _openStockMove(context, product: product),
            onToggle: () => store.setProductActive(product.id, !product.active),
            onDelete: () => _deleteProduct(context, product),
          ),
        const SizedBox(height: 6),
        Text(
          '${products.length} produit(s) affiché(s)',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _movesList(AppStore store, List<StockMove> moves) {
    if (moves.isEmpty) {
      return const EmptyState(
        icon: Icons.swap_vert_rounded,
        title: 'Aucun mouvement',
        message:
            'Les entrées, sorties et ajustements de stock seront historisés ici.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final move in moves.take(150))
          _MoveRow(move: move, settings: store.settings),
        if (moves.length > 150)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Affichage des 150 mouvements les plus récents sur ${moves.length}.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _openServiceForm(
    BuildContext context, {
    ServiceItem? service,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ServiceFormDialog(service: service),
    );
    if (!context.mounted || saved != true) return;
    showAppSnack(
      context,
      service == null ? 'Prestation ajoutée.' : 'Prestation mise à jour.',
    );
  }

  Future<void> _openProductForm(
    BuildContext context, {
    Product? product,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ProductFormDialog(product: product),
    );
    if (!context.mounted || saved != true) return;
    showAppSnack(
      context,
      product == null ? 'Produit ajouté au catalogue.' : 'Produit mis à jour.',
    );
  }

  Future<void> _openStockMove(BuildContext context, {Product? product}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _StockMoveDialog(product: product),
    );
    if (!context.mounted || saved != true) return;
    showAppSnack(context, 'Mouvement de stock enregistré.');
  }

  Future<void> _deleteService(BuildContext context, ServiceItem service) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer la prestation',
      message:
          'Supprimer « ${service.name} » ? La suppression est refusée si la prestation '
          'a déjà été utilisée dans une commande.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final deleted = context.read<AppStore>().deleteService(service.id);
    if (!context.mounted) return;
    showAppSnack(
      context,
      deleted
          ? 'Prestation supprimée.'
          : 'Suppression impossible : cette prestation est utilisée dans des commandes.',
      error: !deleted,
    );
  }

  Future<void> _deleteProduct(BuildContext context, Product product) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer le produit',
      message:
          'Supprimer « ${product.name} » ? La suppression est refusée si le produit '
          'a déjà été vendu ou possède un historique de stock.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final deleted = context.read<AppStore>().deleteProduct(product.id);
    if (!context.mounted) return;
    showAppSnack(
      context,
      deleted
          ? 'Produit supprimé.'
          : 'Suppression impossible : des ventes ou mouvements de stock existent.',
      error: !deleted,
    );
  }
}

class _ServiceRow extends StatelessWidget {
  const _ServiceRow({
    required this.service,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
  });

  final ServiceItem service;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final theme = Theme.of(context);
    final settings = store.settings;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.design_services_rounded,
              size: 19,
              color: AppColors.primary,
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
                        service.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (!service.active) ...[
                      const SizedBox(width: 6),
                      const StatusChip(
                        label: 'Archivée',
                        color: AppColors.rose,
                        dense: true,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${service.category.label} • ${service.unit}'
                  '${service.description.trim().isEmpty ? '' : ' • ${service.description}'}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatMoney(
                  service.price,
                  symbol: settings.currencySymbol,
                  decimals: settings.currency == 'USD' ? 2 : 0,
                ),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
              Text(
                service.unit,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: 9,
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
                case 'toggle':
                  onToggle();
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
              PopupMenuItem(
                value: 'toggle',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    service.active
                        ? Icons.archive_outlined
                        : Icons.unarchive_outlined,
                    size: 18,
                  ),
                  title: Text(service.active ? 'Archiver' : 'Réactiver'),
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

class _ProductRow extends StatelessWidget {
  const _ProductRow({
    required this.product,
    required this.onEdit,
    required this.onMove,
    required this.onToggle,
    required this.onDelete,
  });

  final Product product;
  final VoidCallback onEdit;
  final VoidCallback onMove;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final theme = Theme.of(context);
    final settings = store.settings;
    final margin = product.price - product.purchasePrice;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: (product.lowStock ? AppColors.rose : AppColors.teal)
                  .withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              product.category == ProductCategory.ordinateurs
                  ? Icons.laptop_mac_rounded
                  : Icons.inventory_2_rounded,
              size: 19,
              color: product.lowStock ? AppColors.rose : AppColors.teal,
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
                        product.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (!product.active) ...[
                      const SizedBox(width: 6),
                      const StatusChip(
                        label: 'Archivé',
                        color: AppColors.rose,
                        dense: true,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${product.category.label} • Achat ${formatMoney(product.purchasePrice, symbol: settings.currencySymbol)} '
                  '• Marge ${formatMoney(margin, symbol: settings.currencySymbol)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatMoney(
                  product.price,
                  symbol: settings.currencySymbol,
                  decimals: settings.currency == 'USD' ? 2 : 0,
                ),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
              StatusChip(
                label: '${product.stock} ${product.unit}',
                color: product.stock <= 0
                    ? AppColors.rose
                    : product.lowStock
                    ? AppColors.amber
                    : AppColors.teal,
                dense: true,
              ),
            ],
          ),
          PopupMenuButton<String>(
            tooltip: 'Actions',
            onSelected: (value) {
              switch (value) {
                case 'edit':
                  onEdit();
                case 'move':
                  onMove();
                case 'toggle':
                  onToggle();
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
                value: 'move',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.swap_vert_rounded, size: 18),
                  title: Text('Mouvement de stock'),
                ),
              ),
              PopupMenuItem(
                value: 'toggle',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    product.active
                        ? Icons.archive_outlined
                        : Icons.unarchive_outlined,
                    size: 18,
                  ),
                  title: Text(product.active ? 'Archiver' : 'Réactiver'),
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

class _MoveRow extends StatelessWidget {
  const _MoveRow({required this.move, required this.settings});

  final StockMove move;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entry = move.quantity >= 0;
    final color = entry ? AppColors.green : AppColors.rose;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              entry ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
              size: 16,
              color: color,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${move.productName} • ${move.type}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${formatDateTime(move.date)} • ${move.reason} • ${move.userName}',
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
          Text(
            '${move.quantity > 0 ? '+' : ''}${move.quantity}',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceFormDialog extends StatefulWidget {
  const _ServiceFormDialog({this.service});

  final ServiceItem? service;

  @override
  State<_ServiceFormDialog> createState() => _ServiceFormDialogState();
}

class _ServiceFormDialogState extends State<_ServiceFormDialog> {
  late final TextEditingController _name;
  late final TextEditingController _unit;
  late final TextEditingController _price;
  late final TextEditingController _description;
  late ServiceCategory _category;
  String? _error;

  @override
  void initState() {
    super.initState();
    final service = widget.service;
    _name = TextEditingController(text: service?.name ?? '');
    _unit = TextEditingController(text: service?.unit ?? 'unité');
    _price = TextEditingController(
      text: service == null ? '' : service.price.toStringAsFixed(0),
    );
    _description = TextEditingController(text: service?.description ?? '');
    _category = service?.category ?? ServiceCategory.impression;
  }

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    _price.dispose();
    _description.dispose();
    super.dispose();
  }

  void _save() {
    final store = context.read<AppStore>();
    final price = parseAmount(_price.text);
    if (price == null || price < 0) {
      setState(() => _error = 'Indiquez un prix valide.');
      return;
    }
    try {
      if (widget.service == null) {
        store.addService(
          name: _name.text,
          category: _category,
          unit: _unit.text,
          price: price,
          description: _description.text,
        );
      } else {
        final existing = widget.service!;
        store.updateService(
          ServiceItem(
            id: existing.id,
            name: _name.text.trim(),
            category: _category,
            unit: _unit.text.trim().isEmpty ? 'unité' : _unit.text.trim(),
            price: price,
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
      title: widget.service == null
          ? 'Nouvelle prestation'
          : 'Modifier la prestation',
      subtitle: 'Prix, unité de facturation et catégorie.',
      maxWidth: 620,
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
              labelText: 'Libellé *',
              prefixIcon: Icon(Icons.design_services_outlined, size: 19),
            ),
          ),
          const SizedBox(height: 14),
          FormGrid(
            children: [
              AppDropdown<ServiceCategory>(
                label: 'Catégorie',
                icon: Icons.category_outlined,
                value: _category,
                items: [
                  for (final category in ServiceCategory.values)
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
                controller: _unit,
                decoration: const InputDecoration(
                  labelText: 'Unité',
                  prefixIcon: Icon(Icons.straighten_rounded, size: 19),
                ),
              ),
              TextField(
                controller: _price,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Prix unitaire *',
                  prefixIcon: const Icon(Icons.payments_outlined, size: 19),
                  suffixText: settings.currencySymbol,
                ),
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

class _ProductFormDialog extends StatefulWidget {
  const _ProductFormDialog({this.product});

  final Product? product;

  @override
  State<_ProductFormDialog> createState() => _ProductFormDialogState();
}

class _ProductFormDialogState extends State<_ProductFormDialog> {
  late final TextEditingController _name;
  late final TextEditingController _unit;
  late final TextEditingController _purchase;
  late final TextEditingController _price;
  late final TextEditingController _stock;
  late final TextEditingController _alert;
  late ProductCategory _category;
  String? _error;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    _name = TextEditingController(text: product?.name ?? '');
    _unit = TextEditingController(text: product?.unit ?? 'pièce');
    _purchase = TextEditingController(
      text: product == null ? '' : product.purchasePrice.toStringAsFixed(0),
    );
    _price = TextEditingController(
      text: product == null ? '' : product.price.toStringAsFixed(0),
    );
    _stock = TextEditingController(text: '${product?.stock ?? 0}');
    _alert = TextEditingController(text: '${product?.alertLevel ?? 2}');
    _category = product?.category ?? ProductCategory.ordinateurs;
  }

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    _purchase.dispose();
    _price.dispose();
    _stock.dispose();
    _alert.dispose();
    super.dispose();
  }

  void _save() {
    final store = context.read<AppStore>();
    final purchase = parseAmount(_purchase.text);
    final price = parseAmount(_price.text);
    final stock = parseIntValue(_stock.text);
    final alert = parseIntValue(_alert.text) ?? 2;
    if (purchase == null || purchase < 0 || price == null || price < 0) {
      setState(() => _error = 'Les prix doivent être valides.');
      return;
    }
    if (stock == null || stock < 0) {
      setState(() => _error = 'Le stock doit être un nombre positif.');
      return;
    }
    try {
      if (widget.product == null) {
        store.addProduct(
          name: _name.text,
          category: _category,
          unit: _unit.text,
          purchasePrice: purchase,
          price: price,
          stock: stock,
          alertLevel: alert,
        );
      } else {
        final existing = widget.product!;
        store.updateProduct(
          existing.copyWith(
            name: _name.text.trim(),
            category: _category,
            unit: _unit.text.trim().isEmpty ? 'unité' : _unit.text.trim(),
            purchasePrice: purchase,
            price: price,
            stock: stock,
            alertLevel: alert < 0 ? 0 : alert,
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
      title: widget.product == null ? 'Nouveau produit' : 'Modifier le produit',
      subtitle: 'Les ventes déduisent automatiquement le stock.',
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
              labelText: 'Nom du produit *',
              prefixIcon: Icon(Icons.inventory_2_outlined, size: 19),
            ),
          ),
          const SizedBox(height: 14),
          FormGrid(
            children: [
              AppDropdown<ProductCategory>(
                label: 'Catégorie',
                icon: Icons.category_outlined,
                value: _category,
                items: [
                  for (final category in ProductCategory.values)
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
                controller: _unit,
                decoration: const InputDecoration(
                  labelText: 'Unité',
                  prefixIcon: Icon(Icons.straighten_rounded, size: 19),
                ),
              ),
              TextField(
                controller: _purchase,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Prix d’achat',
                  prefixIcon: const Icon(Icons.shopping_bag_outlined, size: 19),
                  suffixText: settings.currencySymbol,
                ),
              ),
              TextField(
                controller: _price,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Prix de vente *',
                  prefixIcon: const Icon(Icons.sell_outlined, size: 19),
                  suffixText: settings.currencySymbol,
                ),
              ),
              TextField(
                controller: _stock,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Stock',
                  prefixIcon: Icon(Icons.warehouse_outlined, size: 19),
                ),
              ),
              TextField(
                controller: _alert,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Seuil d’alerte',
                  prefixIcon: Icon(
                    Icons.notification_important_outlined,
                    size: 19,
                  ),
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

class _StockMoveDialog extends StatefulWidget {
  const _StockMoveDialog({this.product});

  final Product? product;

  @override
  State<_StockMoveDialog> createState() => _StockMoveDialogState();
}

class _StockMoveDialogState extends State<_StockMoveDialog> {
  final _quantity = TextEditingController();
  final _reason = TextEditingController();
  late String _type;
  String? _productId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _productId = widget.product?.id;
    _type = 'Entrée';
  }

  @override
  void dispose() {
    _quantity.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    final store = context.read<AppStore>();
    if (_productId == null) {
      setState(() => _error = 'Sélectionnez un produit.');
      return;
    }
    final raw = parseIntValue(_quantity.text);
    if (raw == null || raw == 0) {
      setState(() => _error = 'Indiquez une quantité non nulle.');
      return;
    }
    final delta = switch (_type) {
      'Entrée' => raw.abs(),
      'Sortie' => -raw.abs(),
      _ => raw,
    };
    try {
      store.adjustStock(
        productId: _productId!,
        delta: delta,
        reason: _reason.text.trim().isEmpty
            ? 'Mouvement manuel — $_type'
            : _reason.text.trim(),
        type: _type,
      );
      Navigator.of(context).pop(true);
    } on StateError catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final product = store.productById(_productId ?? '');
    return AppDialog(
      title: 'Mouvement de stock',
      subtitle: 'Entrée, sortie ou ajustement d’inventaire.',
      maxWidth: 560,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Annuler'),
        ),
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.check_rounded, size: 18),
          label: const Text('Enregistrer'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppDropdown<String>(
            label: 'Produit',
            icon: Icons.inventory_2_outlined,
            value: _productId,
            items: [
              for (final item in store.sortedProducts)
                DropdownMenuItem(
                  value: item.id,
                  child: Text('${item.name} — ${item.stock} ${item.unit}'),
                ),
            ],
            onChanged: (value) => setState(() => _productId = value),
          ),
          if (product != null) ...[
            const SizedBox(height: 8),
            InfoBanner(
              message:
                  'Stock actuel : ${product.stock} ${product.unit} • seuil ${product.alertLevel}',
              icon: Icons.inventory_2_rounded,
            ),
          ],
          const SizedBox(height: 14),
          FormGrid(
            children: [
              AppDropdown<String>(
                label: 'Type de mouvement',
                icon: Icons.swap_vert_rounded,
                value: _type,
                items: const [
                  DropdownMenuItem(value: 'Entrée', child: Text('Entrée')),
                  DropdownMenuItem(value: 'Sortie', child: Text('Sortie')),
                  DropdownMenuItem(
                    value: 'Ajustement',
                    child: Text('Ajustement (±)'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _type = value);
                },
              ),
              TextField(
                controller: _quantity,
                keyboardType: const TextInputType.numberWithOptions(
                  signed: true,
                ),
                decoration: InputDecoration(
                  labelText: _type == 'Ajustement'
                      ? 'Quantité signée (±)'
                      : 'Quantité',
                  prefixIcon: const Icon(Icons.numbers_rounded, size: 19),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _reason,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Motif',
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
