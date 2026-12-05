import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../data/app_store.dart';
import '../models/models.dart';
import '../services/pdf_service.dart';
import 'common.dart';
import 'forms.dart';

/// Ouvre le formulaire d'encaissement et enregistre le paiement.
///
/// Retourne le paiement créé, ou null si l'utilisateur annule.
Future<Payment?> showPaymentDialog(
  BuildContext context, {
  required PaymentSource sourceType,
  String? sourceId,
  String? clientId,
  String clientName = '',
  required String label,
  required double balance,
  bool freeAmount = false,
}) {
  return showDialog<Payment>(
    context: context,
    builder: (_) => _PaymentDialog(
      sourceType: sourceType,
      sourceId: sourceId,
      clientId: clientId,
      clientName: clientName,
      label: label,
      balance: balance,
      freeAmount: freeAmount,
    ),
  );
}

/// Affiche une confirmation et propose le reçu du paiement.
void showPaymentRecorded(BuildContext context, Payment payment) {
  final store = context.read<AppStore>();
  showAppSnack(
    context,
    'Encaissement ${payment.number} • ${formatMoney(payment.amount, symbol: store.settings.currencySymbol, decimals: store.settings.currency == 'USD' ? 2 : 0)}',
    action: SnackBarAction(
      label: 'Reçu PDF',
      onPressed: () {
        PdfService.printReceipt(payment: payment, settings: store.settings);
      },
    ),
  );
}

class _PaymentDialog extends StatefulWidget {
  const _PaymentDialog({
    required this.sourceType,
    required this.label,
    required this.balance,
    required this.freeAmount,
    this.sourceId,
    this.clientId,
    this.clientName = '',
  });

  final PaymentSource sourceType;
  final String? sourceId;
  final String? clientId;
  final String clientName;
  final String label;
  final double balance;
  final bool freeAmount;

  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog> {
  late final TextEditingController _amount;
  final _note = TextEditingController();
  PaymentMethod _method = PaymentMethod.especes;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.freeAmount) {
      _amount = TextEditingController();
    } else {
      final value = widget.balance <= 0 ? 0.0 : widget.balance;
      _amount = TextEditingController(text: _plainAmount(value));
    }
  }

  String _plainAmount(double value) {
    final decimals = value % 1 == 0 ? 0 : 2;
    return value.toStringAsFixed(decimals);
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _setAmount(double value) {
    if (value <= 0) return;
    _amount.text = _plainAmount(value);
    setState(() => _error = null);
  }

  void _submit() {
    final store = context.read<AppStore>();
    final amount = parseAmount(_amount.text);
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Saisissez un montant supérieur à zéro.');
      return;
    }
    if (!widget.freeAmount && amount > widget.balance + 0.5) {
      setState(
        () => _error =
            'Le montant dépasse le solde restant de '
            '${formatMoney(widget.balance, symbol: store.settings.currencySymbol)}.',
      );
      return;
    }
    try {
      final payment = store.addPayment(
        sourceType: widget.sourceType,
        sourceId: widget.sourceId,
        clientId: widget.clientId,
        clientName: widget.clientName,
        label: widget.label,
        amount: amount,
        method: _method,
        note: _note.text,
      );
      Navigator.of(context).pop(payment);
    } on StateError catch (error) {
      setState(() => _error = error.message);
    } catch (error) {
      setState(() => _error = 'Encaissement impossible : $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final settings = store.settings;
    final theme = Theme.of(context);
    final remaining = widget.freeAmount ? null : widget.balance;

    return AppDialog(
      title: 'Encaisser un paiement',
      subtitle: '${widget.sourceType.label} • ${widget.label}',
      maxWidth: 560,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.payments_rounded, size: 18),
          label: const Text('Enregistrer'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.clientName.trim().isNotEmpty) ...[
            LabelValue(label: 'Client', value: widget.clientName),
            const SizedBox(height: 12),
          ],
          if (remaining != null) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.16),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.account_balance_wallet_rounded,
                    color: AppColors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Solde restant à encaisser',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      MoneyText(
                        remaining,
                        style: theme.textTheme.titleMedium,
                        color: AppColors.primary,
                      ),
                      SecondaryMoney(remaining, compact: true),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          TextField(
            controller: _amount,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: 'Montant reçu',
              prefixIcon: const Icon(Icons.payments_outlined, size: 19),
              suffixText: settings.currencySymbol,
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
          if (remaining != null && remaining > 0) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  label: const Text('Solde total'),
                  onPressed: () => _setAmount(remaining),
                ),
                ActionChip(
                  label: const Text('25 %'),
                  onPressed: () => _setAmount(remaining * 0.25),
                ),
                ActionChip(
                  label: const Text('50 %'),
                  onPressed: () => _setAmount(remaining * 0.5),
                ),
                ActionChip(
                  label: const Text('75 %'),
                  onPressed: () => _setAmount(remaining * 0.75),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          AppDropdown<PaymentMethod>(
            label: 'Mode de paiement',
            icon: Icons.credit_card_rounded,
            value: _method,
            items: [
              for (final method in PaymentMethod.values)
                DropdownMenuItem(value: method, child: Text(method.label)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _method = value);
            },
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _note,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Note (facultatif)',
              prefixIcon: Icon(Icons.notes_rounded, size: 19),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            InfoBanner(
              message: _error!,
              color: theme.colorScheme.error,
              icon: Icons.error_outline_rounded,
            ),
          ],
          const SizedBox(height: 12),
          const FormHint(
            'Le paiement est immédiatement enregistré dans la caisse et dans le journal d’activité.',
          ),
        ],
      ),
    );
  }
}
