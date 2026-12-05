import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../data/app_store.dart';
import '../models/models.dart';
import '../services/pdf_service.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';

class PosPage extends StatefulWidget {
  const PosPage({super.key});

  @override
  State<PosPage> createState() => _PosPageState();
}

class _PosPageState extends State<PosPage> {
  final _search = TextEditingController();
  final _clientName = TextEditingController();
  final _discount = TextEditingController();
  final _note = TextEditingController();
  final Map<String, int> _cart = {};
  String _query = '';
  ProductCategory? _category;
  String? _clientId;
  PaymentMethod _method = PaymentMethod.especes;
  String? _error;

  @override
  void dispose() {
    _search.dispose();
    _clientName.dispose();
    _discount.dispose();
    _note.dispose();
    super.dispose();
  }

  List<Product> _products(AppStore store) {
    final query = _query.trim().toLowerCase();
    return store.sortedProducts.where((product) {
      if (!product.active) return false;
      if (_category != null && product.category != _category) return false;
      if (query.isEmpty) return true;
      return product.name.toLowerCase().contains(query) ||
          product.category.label.toLowerCase().contains(query);
    }).toList();
  }

  double _subtotal(AppStore store) {
    var total = 0.0;
    for (final entry in _cart.entries) {
      final product = store.productById(entry.key);
      if (product != null) total += product.price * entry.value;
    }
    return total;
  }

  void _add(AppStore store, Product product) {
    final current = _cart[product.id] ?? 0;
    if (current >= product.stock) {
      showAppSnack(
        context,
        'Stock insuffisant pour ${product.name} (${product.stock} disponible(s)).',
        error: true,
      );
      return;
    }
    setState(() {
      _cart[product.id] = current + 1;
      _error = null;
    });
  }

  void _remove(String productId) {
    final current = _cart[productId] ?? 0;
    setState(() {
      if (current <= 1) {
        _cart.remove(productId);
      } else {
        _cart[productId] = current - 1;
      }
    });
  }

  void _checkout() {
    final store = context.read<AppStore>();
    if (_cart.isEmpty) return;
    try {
      final sale = store.createSale(
        clientId: _clientId,
        clientName: _clientName.text,
        quantities: _cart,
        method: _method,
        discount: parseAmount(_discount.text) ?? 0,
        note: _note.text,
      );
      setState(() {
        _cart.clear();
        _discount.clear();
        _note.clear();
        _error = null;
      });
      showAppSnack(
        context,
        'Vente ${sale.number} enregistrée et encaissée.',
        action: SnackBarAction(
          label: 'Facture PDF',
          onPressed: () async {
            try {
              final invoice = store.ensureSaleInvoice(sale.id);
              await PdfService.printInvoice(
                invoice: invoice,
                settings: store.settings,
                payments: store.payments
                    .where(
                      (payment) =>
                          payment.sourceType == PaymentSource.vente &&
                          payment.sourceId == sale.id,
                    )
                    .toList(),
              );
            } catch (error) {
              if (!mounted) return;
              showAppSnack(context, 'PDF impossible : $error', error: true);
            }
          },
        ),
      );
    } on StateError catch (error) {
      setState(() => _error = error.message);
    } catch (error) {
      setState(() => _error = 'Vente impossible : $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final products = _products(store);
    final cartCount = _cart.values.fold<int>(0, (sum, value) => sum + value);
    final subtotal = _subtotal(store);
    final discount = parseAmount(_discount.text) ?? 0;
    final total = (subtotal - discount).clamp(0, double.infinity).toDouble();
    final today = store.paymentsBetween(DateTime.now(), DateTime.now());
    final salesToday = store.sales
        .where((sale) => isSameDay(sale.createdAt, DateTime.now()))
        .toList();

    String money(double value) => formatMoney(
      value,
      symbol: store.settings.currencySymbol,
      decimals: store.settings.currency == 'USD' ? 2 : 0,
    );

    return AppPage(
      children: [
        PageHeader(
          title: 'Ventes de matériel',
          subtitle:
              'Vendez ordinateurs, accessoires et consommables avec sortie de stock automatique.',
          actions: [
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _cart.clear();
                  _discount.clear();
                  _note.clear();
                  _clientId = null;
                  _clientName.clear();
                  _error = null;
                });
              },
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Vider le panier'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 220,
          children: [
            StatCard(
              label: 'Ventes du jour',
              value: '${salesToday.length}',
              icon: Icons.point_of_sale_rounded,
              color: AppColors.teal,
              caption: '${today.length} encaissement(s) aujourd’hui',
            ),
            StatCard(
              label: 'Recettes du jour',
              value: money(store.revenueToday),
              icon: Icons.payments_rounded,
              color: AppColors.green,
              caption: 'Toutes activités confondues',
            ),
            StatCard(
              label: 'Panier en cours',
              value: '$cartCount article${cartCount > 1 ? 's' : ''}',
              icon: Icons.shopping_cart_rounded,
              color: AppColors.primary,
              caption: '${_cart.length} produit(s) sélectionné(s)',
            ),
            StatCard(
              label: 'Stock faible',
              value: '${store.lowStockProducts.length}',
              icon: Icons.warning_amber_rounded,
              color: store.lowStockProducts.isEmpty
                  ? AppColors.teal
                  : AppColors.rose,
              caption: 'Produits à réapprovisionner',
            ),
          ],
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 1040;
            final catalogue = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      LayoutBuilder(
                        builder: (context, inner) {
                          final filter = AppDropdown<ProductCategory?>(
                            label: 'Catégorie',
                            icon: Icons.category_outlined,
                            value: _category,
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
                                setState(() => _category = value),
                          );
                          if (inner.maxWidth >= 620) {
                            return Row(
                              children: [
                                AppSearchField(
                                  controller: _search,
                                  hint: 'Rechercher un produit…',
                                  onChanged: (value) =>
                                      setState(() => _query = value),
                                ),
                                const SizedBox(width: 12),
                                SizedBox(width: 210, child: filter),
                              ],
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              AppSearchField(
                                controller: _search,
                                width: double.infinity,
                                hint: 'Rechercher un produit…',
                                onChanged: (value) =>
                                    setState(() => _query = value),
                              ),
                              const SizedBox(height: 10),
                              filter,
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      if (products.isEmpty)
                        const EmptyState(
                          icon: Icons.inventory_2_outlined,
                          title: 'Aucun produit disponible',
                          message:
                              'Ajoutez des produits au catalogue ou modifiez les filtres.',
                        )
                      else
                        ResponsiveGrid(
                          minItemWidth: 205,
                          spacing: 12,
                          children: [
                            for (final product in products)
                              _ProductCard(
                                product: product,
                                quantity: _cart[product.id] ?? 0,
                                currencySymbol: store.settings.currencySymbol,
                                decimals: store.settings.currency == 'USD'
                                    ? 2
                                    : 0,
                                onAdd: () => _add(store, product),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            );
            final cart = _CartPanel(
              cart: _cart,
              subtotal: subtotal,
              discount: discount,
              total: total,
              clientId: _clientId,
              clientName: _clientName,
              discountController: _discount,
              note: _note,
              method: _method,
              error: _error,
              clients: store.sortedClients,
              settings: store.settings,
              onClientChanged: (value) {
                setState(() {
                  _clientId = value;
                  if (value != null) {
                    final client = store.clientById(value);
                    if (client != null) _clientName.text = client.name;
                  }
                });
              },
              onMethodChanged: (value) => setState(() => _method = value),
              onRemove: _remove,
              onAdd: (productId) {
                final product = store.productById(productId);
                if (product != null) _add(store, product);
              },
              onCheckout: _checkout,
              onClear: () {
                setState(() {
                  _cart.clear();
                  _discount.clear();
                  _note.clear();
                  _error = null;
                });
              },
              onDiscountChanged: () => setState(() => _error = null),
            );

            if (!wide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [cart, const SizedBox(height: 16), catalogue],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 5, child: catalogue),
                const SizedBox(width: 16),
                SizedBox(width: 350, child: cart),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(
                title: 'Ventes récentes',
                subtitle:
                    'Annulation possible uniquement avant clôture comptable.',
                action: TextButton(
                  onPressed: () => setState(() {}),
                  child: const Text('Actualiser'),
                ),
              ),
              const SizedBox(height: 8),
              if (store.sortedSales.isEmpty)
                const EmptyState(
                  icon: Icons.receipt_outlined,
                  title: 'Aucune vente enregistrée',
                  message:
                      'Les ventes réalisées au comptoir apparaîtront ici avec leur reçu.',
                )
              else
                for (final sale in store.sortedSales.take(10))
                  _SaleRow(
                    sale: sale,
                    onDetails: () => _showSaleDetails(context, sale),
                    onCancel: () => _cancelSale(context, sale),
                    onPdf: () => _printSale(context, sale),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _printSale(BuildContext context, Sale sale) async {
    final store = context.read<AppStore>();
    try {
      final invoice =
          store.invoiceFor(PaymentSource.vente, sale.id) ??
          (sale.cancelled ? null : store.ensureSaleInvoice(sale.id));
      if (invoice == null) {
        if (context.mounted) {
          showAppSnack(
            context,
            'Aucune facture disponible pour cette vente annulée.',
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
                  payment.sourceType == PaymentSource.vente &&
                  payment.sourceId == sale.id,
            )
            .toList(),
      );
    } catch (error) {
      if (context.mounted) {
        showAppSnack(context, 'PDF impossible : $error', error: true);
      }
    }
  }

  Future<void> _cancelSale(BuildContext context, Sale sale) async {
    if (sale.cancelled) {
      showAppSnack(context, 'Cette vente est déjà annulée.', error: true);
      return;
    }
    final reason = await showReasonDialog(
      context,
      title: 'Annuler la vente ${sale.number}',
      message:
          'Le stock sera réintégré et les paiements liés seront retirés de la caisse. '
          'La trace de l’annulation reste dans le journal.',
      confirmLabel: 'Annuler la vente',
      hint: 'Motif de l’annulation',
    );
    if (reason == null || !context.mounted) return;
    try {
      context.read<AppStore>().cancelSale(sale.id, reason: reason);
      if (context.mounted) {
        showAppSnack(context, 'Vente ${sale.number} annulée.');
      }
    } on StateError catch (error) {
      if (context.mounted) showAppSnack(context, error.message, error: true);
    }
  }

  void _showSaleDetails(BuildContext context, Sale sale) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AppDialog(
        title: 'Vente ${sale.number}',
        subtitle: '${sale.clientName} • ${formatDateTime(sale.createdAt)}',
        maxWidth: 720,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Fermer'),
          ),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _printSale(context, sale);
            },
            icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
            label: const Text('Facture PDF'),
          ),
          if (!sale.cancelled)
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.rose),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _cancelSale(context, sale);
              },
              icon: const Icon(Icons.cancel_outlined, size: 17),
              label: const Text('Annuler la vente'),
            ),
        ],
        child: Consumer<AppStore>(
          builder: (context, store, _) {
            final payments = store.payments
                .where(
                  (payment) =>
                      payment.sourceType == PaymentSource.vente &&
                      payment.sourceId == sale.id,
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
                      label: sale.cancelled ? 'Annulée' : 'Encaissée',
                      color: sale.cancelled ? AppColors.rose : AppColors.green,
                    ),
                    StatusChip(
                      label: sale.method.label,
                      color: paymentMethodColor(sale.method),
                    ),
                    StatusChip(
                      label: 'Vendeur : ${sale.seller}',
                      color: AppColors.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                for (final line in sale.items)
                  _DetailLine(
                    description: line.name,
                    quantity: line.quantity,
                    unitPrice: line.unitPrice,
                  ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    SizedBox(
                      width: 260,
                      child: Column(
                        children: [
                          _TotalLine(
                            label: 'Sous-total',
                            value: sale.subtotal,
                            settings: store.settings,
                          ),
                          if (sale.discount > 0)
                            _TotalLine(
                              label: 'Remise',
                              value: -sale.discount,
                              settings: store.settings,
                            ),
                          const Divider(height: 16),
                          _TotalLine(
                            label: 'Total',
                            value: sale.total,
                            settings: store.settings,
                            bold: true,
                            color: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (sale.note.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  LabelValue(
                    label: 'Note',
                    value: sale.note,
                    icon: Icons.notes_rounded,
                  ),
                ],
                if (sale.cancelled) ...[
                  const SizedBox(height: 10),
                  InfoBanner(
                    message: sale.cancelReason.isEmpty
                        ? 'Cette vente a été annulée.'
                        : 'Vente annulée : ${sale.cancelReason}',
                    color: AppColors.rose,
                    icon: Icons.cancel_outlined,
                  ),
                ],
                if (payments.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const SectionTitle(
                    title: 'Paiements',
                    subtitle: 'Encaissements de cette vente',
                  ),
                  for (final payment in payments)
                    _PaymentLine(payment: payment),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.quantity,
    required this.currencySymbol,
    required this.decimals,
    required this.onAdd,
  });

  final Product product;
  final int quantity;
  final String currencySymbol;
  final int decimals;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final low = product.lowStock;
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: product.stock <= 0 ? null : onAdd,
      borderColor: quantity > 0
          ? AppColors.primary.withValues(alpha: 0.45)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: (low ? AppColors.rose : AppColors.teal).withValues(
                    alpha: 0.09,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  product.category == ProductCategory.ordinateurs
                      ? Icons.laptop_mac_rounded
                      : product.category == ProductCategory.consommables
                      ? Icons.print_rounded
                      : Icons.inventory_2_rounded,
                  size: 17,
                  color: low ? AppColors.rose : AppColors.teal,
                ),
              ),
              const Spacer(),
              if (quantity > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$quantity',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            product.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            product.category.label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontSize: 9.5,
            ),
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: Text(
                  formatMoney(
                    product.price,
                    symbol: currencySymbol,
                    decimals: decimals,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
              StatusChip(
                label: product.stock <= 0 ? 'Épuisé' : '${product.stock}',
                color: product.stock <= 0
                    ? AppColors.rose
                    : low
                    ? AppColors.amber
                    : AppColors.teal,
                dense: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CartPanel extends StatelessWidget {
  const _CartPanel({
    required this.cart,
    required this.subtotal,
    required this.discount,
    required this.total,
    required this.clientId,
    required this.clientName,
    required this.discountController,
    required this.note,
    required this.method,
    required this.error,
    required this.clients,
    required this.settings,
    required this.onClientChanged,
    required this.onMethodChanged,
    required this.onRemove,
    required this.onAdd,
    required this.onCheckout,
    required this.onClear,
    required this.onDiscountChanged,
  });

  final Map<String, int> cart;
  final double subtotal;
  final double discount;
  final double total;
  final String? clientId;
  final TextEditingController clientName;
  final TextEditingController discountController;
  final TextEditingController note;
  final PaymentMethod method;
  final String? error;
  final List<Client> clients;
  final AppSettings settings;
  final ValueChanged<String?> onClientChanged;
  final ValueChanged<PaymentMethod> onMethodChanged;
  final ValueChanged<String> onRemove;
  final ValueChanged<String> onAdd;
  final VoidCallback onCheckout;
  final VoidCallback onClear;
  final VoidCallback onDiscountChanged;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            title: 'Panier',
            subtitle: '${cart.length} produit(s) sélectionné(s)',
            action: cart.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Vider',
                    onPressed: onClear,
                    icon: const Icon(Icons.delete_sweep_outlined, size: 19),
                  ),
          ),
          const SizedBox(height: 10),
          if (cart.isEmpty)
            const EmptyState(
              icon: Icons.shopping_cart_outlined,
              title: 'Panier vide',
              message: 'Cliquez sur un produit du catalogue pour l’ajouter.',
            )
          else ...[
            for (final entry in cart.entries)
              _CartLine(
                product: store.productById(entry.key),
                quantity: entry.value,
                settings: settings,
                onAdd: () => onAdd(entry.key),
                onRemove: () => onRemove(entry.key),
              ),
            const Divider(height: 20),
          ],
          AppDropdown<String?>(
            label: 'Client',
            icon: Icons.person_outline_rounded,
            value: clientId,
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('Client de passage'),
              ),
              for (final client in clients)
                DropdownMenuItem<String?>(
                  value: client.id,
                  child: Text(client.name),
                ),
            ],
            onChanged: onClientChanged,
          ),
          const SizedBox(height: 10),
          TextField(
            controller: clientName,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nom sur le reçu',
              prefixIcon: Icon(Icons.badge_outlined, size: 19),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          FormGrid(
            minItemWidth: 130,
            children: [
              AppDropdown<PaymentMethod>(
                label: 'Paiement',
                icon: Icons.credit_card_rounded,
                value: method,
                items: [
                  for (final item in PaymentMethod.values)
                    DropdownMenuItem(value: item, child: Text(item.label)),
                ],
                onChanged: (value) {
                  if (value != null) onMethodChanged(value);
                },
              ),
              TextField(
                controller: discountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Remise',
                  prefixIcon: const Icon(Icons.percent_rounded, size: 19),
                  suffixText: settings.currencySymbol,
                  isDense: true,
                ),
                onChanged: (_) => onDiscountChanged(),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: note,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Note (facultatif)',
              prefixIcon: Icon(Icons.notes_rounded, size: 19),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.055),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.16),
              ),
            ),
            child: Column(
              children: [
                _TotalLine(
                  label: 'Sous-total',
                  value: subtotal,
                  settings: settings,
                ),
                if (discount > 0)
                  _TotalLine(
                    label: 'Remise',
                    value: -discount,
                    settings: settings,
                  ),
                const Divider(height: 12),
                Row(
                  children: [
                    Text(
                      'Total à payer',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        MoneyText(
                          total,
                          style: Theme.of(context).textTheme.titleLarge,
                          color: AppColors.primary,
                        ),
                        SecondaryMoney(total, compact: true),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: 10),
            InfoBanner(
              message: error!,
              color: Theme.of(context).colorScheme.error,
              icon: Icons.error_outline_rounded,
            ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: cart.isEmpty ? null : onCheckout,
            icon: const Icon(Icons.shopping_cart_checkout_rounded, size: 18),
            label: Text(
              cart.isEmpty
                  ? 'Panier vide'
                  : 'Encaisser et enregistrer la vente',
            ),
          ),
        ],
      ),
    );
  }
}

class _CartLine extends StatelessWidget {
  const _CartLine({
    required this.product,
    required this.quantity,
    required this.settings,
    required this.onAdd,
    required this.onRemove,
  });

  final Product? product;
  final int quantity;
  final AppSettings settings;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    if (product == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product!.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  formatMoney(
                    product!.price,
                    symbol: settings.currencySymbol,
                    decimals: settings.currency == 'USD' ? 2 : 0,
                  ),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          _StepButton(icon: Icons.remove_rounded, onPressed: onRemove),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              '$quantity',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          _StepButton(icon: Icons.add_rounded, onPressed: onAdd),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onPressed,
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        child: Icon(icon, size: 14),
      ),
    );
  }
}

class _SaleRow extends StatelessWidget {
  const _SaleRow({
    required this.sale,
    required this.onDetails,
    required this.onCancel,
    required this.onPdf,
  });

  final Sale sale;
  final VoidCallback onDetails;
  final VoidCallback onCancel;
  final VoidCallback onPdf;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onDetails,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: (sale.cancelled ? AppColors.rose : AppColors.teal)
                    .withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                sale.cancelled
                    ? Icons.cancel_outlined
                    : Icons.point_of_sale_rounded,
                size: 18,
                color: sale.cancelled ? AppColors.rose : AppColors.teal,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${sale.number} • ${sale.clientName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${formatDateTime(sale.createdAt)} • ${sale.method.label} • ${sale.totalQuantity} article(s)',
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
            MoneyText(
              sale.total,
              compact: true,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
                decoration: sale.cancelled ? TextDecoration.lineThrough : null,
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Actions',
              onSelected: (value) {
                switch (value) {
                  case 'details':
                    onDetails();
                  case 'pdf':
                    onPdf();
                  case 'cancel':
                    onCancel();
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'details',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.visibility_outlined, size: 18),
                    title: Text('Voir le détail'),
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
                if (!sale.cancelled)
                  const PopupMenuItem(
                    value: 'cancel',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.cancel_outlined,
                        size: 18,
                        color: AppColors.rose,
                      ),
                      title: Text(
                        'Annuler la vente',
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
    final settings = context.watch<AppStore>().settings;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(child: Text(description, style: theme.textTheme.bodySmall)),
          Text(
            '× $quantity',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 100,
            child: Text(
              formatMoney(
                quantity * unitPrice,
                symbol: settings.currencySymbol,
                decimals: settings.currency == 'USD' ? 2 : 0,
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
  const _PaymentLine({required this.payment});

  final Payment payment;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppStore>().settings;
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
