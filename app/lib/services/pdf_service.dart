import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/access.dart';
import '../core/formatters.dart';
import '../data/app_store.dart';
import '../models/models.dart';

/// Génération des documents PDF de VisionX.
///
/// Les documents sont produits en mémoire puis envoyés à l'aperçu
/// d'impression / au partage via le paquet `printing`.
class PdfService {
  const PdfService._();

  static const _ink = PdfColor.fromInt(0xFF0F172A);
  static const _muted = PdfColor.fromInt(0xFF64748B);
  static const _primary = PdfColor.fromInt(0xFF2563EB);
  static const _soft = PdfColor.fromInt(0xFFEFF4FF);
  static const _line = PdfColor.fromInt(0xFFE2E8F0);
  static const _green = PdfColor.fromInt(0xFF15803D);
  static const _rose = PdfColor.fromInt(0xFFBE123C);
  static const _night = PdfColor.fromInt(0xFF02050C);
  static const _electric = PdfColor.fromInt(0xFF0060F0);
  static const _deepBlue = PdfColor.fromInt(0xFF0030A0);
  static const _paper = PdfColor.fromInt(0xFFF7FAFF);

  static String _clean(String value) => value
      .replaceAll('\u00A0', ' ')
      .replaceAll('\u202F', ' ')
      .replaceAll('’', "'")
      .replaceAll('‘', "'")
      .replaceAll('“', '"')
      .replaceAll('”', '"')
      .replaceAll('—', '-')
      .replaceAll('–', '-')
      .replaceAll('…', '...')
      .replaceAll('•', '-')
      .replaceAll('≈', '~');

  static String _money(num value, AppSettings settings) => _clean(
    formatMoney(
      value,
      symbol: settings.currencySymbol,
      decimals: settings.currency == 'USD' ? 2 : 0,
    ),
  );

  static String _secondary(num value, AppSettings settings) => _clean(
    '~ ${formatMoney(settings.toSecondary(value.toDouble()), symbol: settings.secondarySymbol, decimals: settings.secondaryCurrency == 'USD' ? 2 : 0)}',
  );

  static pw.ThemeData get _theme => pw.ThemeData.withFont(
    base: pw.Font.helvetica(),
    bold: pw.Font.helveticaBold(),
  );

  static pw.Widget _text(
    String value, {
    double size = 9,
    PdfColor color = _ink,
    bool bold = false,
    pw.TextAlign align = pw.TextAlign.left,
    int maxLines = 4,
  }) => pw.Text(
    _clean(value),
    maxLines: maxLines,
    style: pw.TextStyle(
      fontSize: size,
      color: color,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
    ),
    textAlign: align,
  );

  static pw.Widget _kv(String label, String value, {double width = 150}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 4),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(
              width: width,
              child: _text(label, size: 8.5, color: _muted),
            ),
            pw.Expanded(child: _text(value, size: 9, bold: true)),
          ],
        ),
      );

  static pw.Widget _companyBlock(AppSettings settings) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      _text(
        settings.companyName.toUpperCase(),
        size: 20,
        bold: true,
        color: _primary,
      ),
      pw.SizedBox(height: 2),
      _text(settings.slogan, size: 8.5, color: _muted),
      pw.SizedBox(height: 8),
      if (settings.address.trim().isNotEmpty)
        _text(settings.address, size: 8.5),
      if (settings.phone.trim().isNotEmpty)
        _text('Tél. ${settings.phone}', size: 8.5),
      if (settings.email.trim().isNotEmpty) _text(settings.email, size: 8.5),
      if (settings.website.trim().isNotEmpty)
        _text(settings.website, size: 8.5),
      if (settings.taxId.trim().isNotEmpty)
        _text('RCCM / ID: ${settings.taxId}', size: 8.5),
    ],
  );

  static pw.Widget _docTitle(String title, String number, DateTime date) =>
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: pw.BoxDecoration(
              color: _primary,
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: _text(title, size: 11, bold: true, color: PdfColors.white),
          ),
          pw.SizedBox(height: 6),
          _text(number, size: 11, bold: true),
          _text(formatDate(date), size: 8.5, color: _muted),
        ],
      );

  static pw.Widget _pageHeader(
    AppSettings settings,
    String title,
    String number,
    DateTime date,
  ) => pw.Column(
    children: [
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(child: _companyBlock(settings)),
          pw.SizedBox(width: 20),
          _docTitle(title, number, date),
        ],
      ),
      pw.SizedBox(height: 12),
      pw.Container(height: 2, color: _primary),
    ],
  );

  static pw.Widget _footer(AppSettings settings) => pw.Container(
    margin: const pw.EdgeInsets.only(top: 12),
    padding: const pw.EdgeInsets.only(top: 6),
    decoration: const pw.BoxDecoration(
      border: pw.Border(top: pw.BorderSide(color: _line, width: 0.6)),
    ),
    child: pw.Row(
      children: [
        pw.Expanded(
          child: _text(
            settings.footerNote.isEmpty
                ? 'Merci de votre confiance.'
                : settings.footerNote,
            size: 7.5,
            color: _muted,
          ),
        ),
        _text(
          '${settings.companyName} - ${settings.phone}',
          size: 7.5,
          color: _muted,
          align: pw.TextAlign.right,
        ),
      ],
    ),
  );

  static pw.Widget _badge(String label, PdfColor color) => pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: pw.BoxDecoration(
      color: PdfColor(color.red, color.green, color.blue, 0.12),
      borderRadius: pw.BorderRadius.circular(10),
      border: pw.Border.all(color: color, width: 0.6),
    ),
    child: _text(label, size: 7.5, bold: true, color: color),
  );

  static pw.Widget _linesTable(
    List<InvoiceLine> lines, {
    String quantityHeader = 'Qté',
    String priceHeader = 'Prix unitaire',
  }) {
    return pw.Table(
      border: pw.TableBorder(
        horizontalInside: const pw.BorderSide(color: _line, width: 0.5),
        bottom: const pw.BorderSide(color: _line, width: 0.5),
      ),
      columnWidths: const {
        0: pw.FlexColumnWidth(5.2),
        1: pw.FlexColumnWidth(1.1),
        2: pw.FlexColumnWidth(2.1),
        3: pw.FlexColumnWidth(2.1),
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: _soft),
          children: [
            _cell('Description', bold: true),
            _cell(quantityHeader, bold: true, align: pw.TextAlign.center),
            _cell(priceHeader, bold: true, align: pw.TextAlign.right),
            _cell('Total', bold: true, align: pw.TextAlign.right),
          ],
        ),
        for (final line in lines)
          pw.TableRow(
            children: [
              _cell(line.description),
              _cell('${line.quantity}', align: pw.TextAlign.center),
              _cell(formatNumber(line.unitPrice), align: pw.TextAlign.right),
              _cell(formatNumber(line.total), align: pw.TextAlign.right),
            ],
          ),
      ],
    );
  }

  static pw.Widget _cell(
    String value, {
    bool bold = false,
    pw.TextAlign align = pw.TextAlign.left,
  }) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 5),
    child: _text(value, size: 8.5, bold: bold, align: align),
  );

  static pw.Widget _totalsBlock({
    required AppSettings settings,
    required double subtotal,
    required double discount,
    required double total,
    double? paid,
    double? balance,
    String? extraLabel,
    String? extraValue,
  }) {
    pw.Widget row(
      String label,
      String value, {
      bool bold = false,
      PdfColor? color,
    }) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 3),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          _text(label, size: 8.5, color: _muted),
          _text(value, size: bold ? 10 : 8.5, bold: bold, color: color ?? _ink),
        ],
      ),
    );

    return pw.Container(
      width: 240,
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: const PdfColor.fromInt(0xFFF8FAFC),
        border: pw.Border.all(color: _line, width: 0.6),
        borderRadius: pw.BorderRadius.circular(5),
      ),
      child: pw.Column(
        children: [
          row('Sous-total', _money(subtotal, settings)),
          if (discount > 0) row('Remise', '- ${_money(discount, settings)}'),
          pw.Divider(color: _line, height: 8),
          row('Total', _money(total, settings), bold: true),
          if (paid != null) row('Déjà payé', _money(paid, settings)),
          if (balance != null)
            row(
              'Solde à payer',
              _money(balance, settings),
              bold: true,
              color: balance <= 0 ? _green : _rose,
            ),
          if (extraLabel != null && extraValue != null)
            row(extraLabel, extraValue),
        ],
      ),
    );
  }

  static pw.Widget _paymentHistory(
    List<Payment> payments,
    AppSettings settings,
  ) {
    if (payments.isEmpty) return pw.SizedBox();
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(height: 14),
        _text('Historique des paiements', size: 10, bold: true),
        pw.SizedBox(height: 5),
        for (final payment in payments)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 3),
            child: pw.Row(
              children: [
                pw.Expanded(
                  child: _text(
                    '${payment.number} • ${formatDate(payment.date)} • ${payment.method.label}',
                    size: 8,
                    color: _muted,
                  ),
                ),
                _text(_money(payment.amount, settings), size: 8.5, bold: true),
              ],
            ),
          ),
      ],
    );
  }

  static Future<void> _preview(
    String name,
    Future<Uint8List> Function() build,
  ) async {
    final bytes = await build();
    await Printing.layoutPdf(name: name, onLayout: (_) async => bytes);
  }

  // -------------------------------------------------------------------------
  // Facture
  // -------------------------------------------------------------------------

  static Future<Uint8List> buildInvoice({
    required Invoice invoice,
    required AppSettings settings,
    required List<Payment> payments,
  }) async {
    final paid = payments.fold<double>(0, (sum, item) => sum + item.amount);
    final balance = invoice.total - paid;
    final document = pw.Document(theme: _theme, title: invoice.number);
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (context) => context.pageNumber == 1
            ? _pageHeader(settings, 'FACTURE', invoice.number, invoice.date)
            : pw.SizedBox(),
        footer: (context) => _footer(settings),
        build: (context) => [
          pw.SizedBox(height: 16),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _text('FACTURÉ À', size: 8, color: _muted, bold: true),
                    pw.SizedBox(height: 3),
                    _text(invoice.clientName, size: 12, bold: true),
                    if (invoice.clientPhone.trim().isNotEmpty)
                      _text(invoice.clientPhone, size: 8.5),
                    pw.SizedBox(height: 7),
                    _badge(
                      invoice.cancelled
                          ? 'ANNULÉE'
                          : balance <= 0.009
                          ? 'PAYÉE'
                          : paid > 0
                          ? 'PARTIELLEMENT PAYÉE'
                          : 'À PAYER',
                      invoice.cancelled
                          ? _rose
                          : balance <= 0.009
                          ? _green
                          : paid > 0
                          ? PdfColor.fromInt(0xFFB45309)
                          : _primary,
                    ),
                  ],
                ),
              ),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    _text('Source', size: 8, color: _muted),
                    _text(invoice.sourceType.label, size: 9, bold: true),
                    pw.SizedBox(height: 4),
                    _text(
                      'Émise par ${invoice.createdBy}',
                      size: 8,
                      color: _muted,
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 18),
          _linesTable(invoice.lines),
          pw.SizedBox(height: 12),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.end,
            children: [
              _totalsBlock(
                settings: settings,
                subtotal: invoice.subtotal,
                discount: invoice.discount,
                total: invoice.total,
                paid: paid,
                balance: balance,
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          _text(
            'Contre-valeur : ${_secondary(invoice.total, settings)}',
            size: 8,
            color: _muted,
            align: pw.TextAlign.right,
          ),
          if (invoice.notes.trim().isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _text('Notes', size: 8, color: _muted, bold: true),
            pw.SizedBox(height: 2),
            _text(invoice.notes, size: 8.5),
          ],
          _paymentHistory(payments, settings),
          pw.SizedBox(height: 18),
          pw.Container(
            padding: const pw.EdgeInsets.all(9),
            decoration: pw.BoxDecoration(
              color: _soft,
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: _text(
              'Merci de votre confiance. Les marchandises vendues ne sont ni reprises ni échangées '
              'après validation, sauf accord particulier.',
              size: 7.5,
              color: _muted,
            ),
          ),
        ],
      ),
    );
    return document.save();
  }

  static Future<void> printInvoice({
    required Invoice invoice,
    required AppSettings settings,
    required List<Payment> payments,
  }) => _preview(
    'Facture ${invoice.number}',
    () =>
        buildInvoice(invoice: invoice, settings: settings, payments: payments),
  );

  // -------------------------------------------------------------------------
  // Reçu
  // -------------------------------------------------------------------------

  static Future<Uint8List> buildReceipt({
    required Payment payment,
    required AppSettings settings,
  }) async {
    final document = pw.Document(theme: _theme, title: payment.number);
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(26),
        header: (context) =>
            _pageHeader(settings, 'REÇU', payment.number, payment.date),
        footer: (context) => _footer(settings),
        build: (context) => [
          pw.SizedBox(height: 18),
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: _soft,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: _line, width: 0.7),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _text('MONTANT REÇU', size: 8, color: _muted, bold: true),
                pw.SizedBox(height: 3),
                _text(
                  _money(payment.amount, settings),
                  size: 22,
                  bold: true,
                  color: _green,
                ),
                _text(
                  'Contre-valeur : ${_secondary(payment.amount, settings)}',
                  size: 8,
                  color: _muted,
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          _kv('Client', payment.clientName),
          _kv('Date', formatDateTime(payment.date)),
          _kv('Mode de paiement', payment.method.label),
          _kv('Activité', payment.sourceType.label),
          _kv('Libellé', payment.label),
          _kv('Reçu par', payment.receivedBy),
          if (payment.note.trim().isNotEmpty) _kv('Note', payment.note),
          pw.SizedBox(height: 18),
          pw.Divider(color: _line),
          pw.SizedBox(height: 8),
          _text(
            'Ce reçu atteste du paiement des sommes indiquées ci-dessus. '
            'Conservez-le pour toute réclamation.',
            size: 7.5,
            color: _muted,
          ),
          pw.SizedBox(height: 26),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _text('Signature du client', size: 8, color: _muted),
              _text('Pour ${settings.companyName}', size: 8, color: _muted),
            ],
          ),
        ],
      ),
    );
    return document.save();
  }

  static Future<void> printReceipt({
    required Payment payment,
    required AppSettings settings,
  }) => _preview(
    'Reçu ${payment.number}',
    () => buildReceipt(payment: payment, settings: settings),
  );

  // -------------------------------------------------------------------------
  // Bon de commande
  // -------------------------------------------------------------------------

  static Future<Uint8List> buildOrder({
    required Order order,
    required AppSettings settings,
    required List<Payment> payments,
  }) async {
    final paid = payments.fold<double>(0, (sum, item) => sum + item.amount);
    final lines = order.lines
        .map(
          (line) => InvoiceLine(
            description: line.description,
            quantity: line.quantity,
            unitPrice: line.unitPrice,
          ),
        )
        .toList();
    final document = pw.Document(theme: _theme, title: order.number);
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (context) => context.pageNumber == 1
            ? _pageHeader(
                settings,
                'BON DE COMMANDE',
                order.number,
                order.createdAt,
              )
            : pw.SizedBox(),
        footer: (context) => _footer(settings),
        build: (context) => [
          pw.SizedBox(height: 16),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _text('CLIENT', size: 8, color: _muted, bold: true),
                    pw.SizedBox(height: 3),
                    _text(order.clientName, size: 12, bold: true),
                    if (order.clientPhone.trim().isNotEmpty)
                      _text(order.clientPhone, size: 8.5),
                    pw.SizedBox(height: 7),
                    _badge(order.status.label, _primary),
                  ],
                ),
              ),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    _kv('Priorité', order.priority.label),
                    _kv(
                      'Assignée à',
                      order.assignedTo.isEmpty
                          ? 'Non assignée'
                          : order.assignedTo,
                    ),
                    _kv('Livraison', formatDate(order.dueDate)),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 18),
          _linesTable(lines),
          pw.SizedBox(height: 12),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.end,
            children: [
              _totalsBlock(
                settings: settings,
                subtotal: order.subtotal,
                discount: order.discount,
                total: order.total,
                paid: paid,
                balance: order.total - paid,
              ),
            ],
          ),
          if (order.notes.trim().isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _text('Instructions / notes', size: 8, color: _muted, bold: true),
            pw.SizedBox(height: 2),
            _text(order.notes, size: 8.5),
          ],
          _paymentHistory(payments, settings),
          pw.SizedBox(height: 24),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _text('Réception des travaux', size: 8, color: _muted),
              _text('Pour ${settings.companyName}', size: 8, color: _muted),
            ],
          ),
        ],
      ),
    );
    return document.save();
  }

  static Future<void> printOrder({
    required Order order,
    required AppSettings settings,
    required List<Payment> payments,
  }) => _preview(
    'Commande ${order.number}',
    () => buildOrder(order: order, settings: settings, payments: payments),
  );

  // -------------------------------------------------------------------------
  // Rapport d'activité
  // -------------------------------------------------------------------------

  static pw.Widget _statBox(String label, String value, PdfColor color) =>
      pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.all(9),
          decoration: pw.BoxDecoration(
            color: PdfColor(color.red, color.green, color.blue, 0.07),
            borderRadius: pw.BorderRadius.circular(5),
            border: pw.Border.all(color: _line, width: 0.5),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _text(label, size: 7.5, color: _muted),
              pw.SizedBox(height: 3),
              _text(value, size: 11, bold: true, color: color),
            ],
          ),
        ),
      );

  static pw.Widget _simpleTable(
    List<String> headers,
    List<List<String>> rows, {
    List<double>? flex,
  }) {
    return pw.Table(
      border: pw.TableBorder(
        horizontalInside: const pw.BorderSide(color: _line, width: 0.5),
        bottom: const pw.BorderSide(color: _line, width: 0.5),
      ),
      columnWidths: {
        for (var index = 0; index < headers.length; index++)
          index: pw.FlexColumnWidth(flex?[index] ?? 1),
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: _soft),
          children: [for (final header in headers) _cell(header, bold: true)],
        ),
        for (final row in rows)
          pw.TableRow(
            children: [
              for (var index = 0; index < row.length; index++)
                _cell(
                  row[index],
                  align: index == 0 ? pw.TextAlign.left : pw.TextAlign.right,
                ),
            ],
          ),
      ],
    );
  }

  static Future<Uint8List> buildReport({
    required AppStore store,
    required DateTime start,
    required DateTime end,
  }) async {
    final settings = store.settings;
    final revenue = store.revenueBetween(start, end);
    final expenses = store.expensesBetweenTotal(start, end);
    final profit = revenue - expenses;
    final payments = store.paymentsBetween(start, end);
    final bySource = store.revenueBySource(start, end);
    final byMethod = store.revenueByMethod(start, end);
    final expensesByCategory = store.expensesByCategory(start, end);
    final services = store.topServices(start, end);
    final products = store.topProducts(start, end);
    final canCash = store.can(AppModule.cash);
    final canInvoices = store.can(AppModule.invoices);
    final canCatalog = store.can(AppModule.catalog);
    final canOrders = store.can(AppModule.orders);
    final closures = store.visibleClosures
        .where(
          (closure) =>
              !closure.date.isBefore(startOfDay(start)) &&
              !closure.date.isAfter(endOfDay(end)),
        )
        .toList();

    final document = pw.Document(theme: _theme, title: 'Rapport d’activité');
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (context) => context.pageNumber == 1
            ? _pageHeader(settings, 'RAPPORT', formatPeriod(start, end), end)
            : pw.SizedBox(),
        footer: (context) => _footer(settings),
        build: (context) => [
          pw.SizedBox(height: 14),
          _text('Rapport d’activité', size: 16, bold: true),
          _text(
            'Période : ${formatPeriod(start, end)} • ${payments.length} encaissement(s)',
            size: 8.5,
            color: _muted,
          ),
          pw.SizedBox(height: 12),
          pw.Row(
            children: [
              _statBox('Recettes', _money(revenue, settings), _green),
              if (canCash) ...[
                pw.SizedBox(width: 6),
                _statBox('Dépenses', _money(expenses, settings), _rose),
                pw.SizedBox(width: 6),
                _statBox(
                  'Bénéfice',
                  _money(profit, settings),
                  profit >= 0 ? _primary : _rose,
                ),
              ],
            ],
          ),
          if (canInvoices || canCash) ...[
            pw.SizedBox(height: 6),
            pw.Row(
              children: [
                if (canInvoices)
                  _statBox(
                    'Créances clients',
                    _money(store.totalReceivables, settings),
                    _rose,
                  ),
                if (canCash) ...[
                  if (canInvoices) pw.SizedBox(width: 6),
                  _statBox(
                    'Caisse théorique',
                    _money(store.todayTheoreticalCash, settings),
                    _primary,
                  ),
                  pw.SizedBox(width: 6),
                  _statBox('Clôtures', '${closures.length}', _muted),
                ],
              ],
            ),
          ],
          pw.SizedBox(height: 16),
          _text('Recettes par activité', size: 10, bold: true),
          pw.SizedBox(height: 4),
          _simpleTable(
            ['Activité', 'Montant', 'Part'],
            [
              for (final entry in bySource.entries)
                if (entry.value != 0)
                  [
                    entry.key.label,
                    _money(entry.value, settings),
                    revenue <= 0
                        ? '0 %'
                        : '${(entry.value / revenue * 100).toStringAsFixed(1)} %',
                  ],
            ],
            flex: [3, 2, 1],
          ),
          pw.SizedBox(height: 14),
          _text('Moyens de paiement', size: 10, bold: true),
          pw.SizedBox(height: 4),
          _simpleTable(
            ['Moyen', 'Montant', 'Part'],
            [
              for (final entry in byMethod.entries)
                if (entry.value != 0)
                  [
                    entry.key.label,
                    _money(entry.value, settings),
                    revenue <= 0
                        ? '0 %'
                        : '${(entry.value / revenue * 100).toStringAsFixed(1)} %',
                  ],
            ],
            flex: [3, 2, 1],
          ),
          if (canCash) ...[
            pw.SizedBox(height: 14),
            _text('Dépenses par catégorie', size: 10, bold: true),
            pw.SizedBox(height: 4),
            _simpleTable(
              ['Catégorie', 'Montant'],
              [
                for (final entry in expensesByCategory.entries)
                  if (entry.value != 0)
                    [entry.key.label, _money(entry.value, settings)],
              ],
              flex: [4, 2],
            ),
          ],
          if (canOrders && services.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _text(
              'Prestations les plus vendues (commandes)',
              size: 10,
              bold: true,
            ),
            pw.SizedBox(height: 4),
            _simpleTable(
              ['Prestation', 'Quantité', 'Chiffre'],
              [
                for (final item in services)
                  [
                    item.name,
                    '${item.quantity}',
                    _money(item.revenue, settings),
                  ],
              ],
              flex: [5, 1.2, 2],
            ),
          ],
          if (canCatalog && products.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _text('Produits les plus vendus', size: 10, bold: true),
            pw.SizedBox(height: 4),
            _simpleTable(
              ['Produit', 'Qté', 'CA', 'Marge'],
              [
                for (final item in products)
                  [
                    item.name,
                    '${item.quantity}',
                    _money(item.revenue, settings),
                    _money(item.profit, settings),
                  ],
              ],
              flex: [5, 1, 2, 2],
            ),
          ],
        ],
      ),
    );
    return document.save();
  }

  static Future<void> printReport({
    required AppStore store,
    required DateTime start,
    required DateTime end,
  }) => _preview(
    'Rapport ${formatDate(start)} - ${formatDate(end)}',
    () => buildReport(store: store, start: start, end: end),
  );

  // -------------------------------------------------------------------------
  // Rapport de caisse
  // -------------------------------------------------------------------------

  static Future<Uint8List> buildCashReport({
    required AppStore store,
    required DateTime date,
  }) async {
    final settings = store.settings;
    final payments = store.paymentsBetween(date, date);
    final expenses = store.expensesBetween(date, date);
    final methods = store.methodTotalsOn(date);
    final cashIn = store.cashInOn(date);
    final cashOut = store.expensesOn(date);
    CashClosure? closure;
    for (final item in store.closures) {
      if (isSameDay(item.date, date)) {
        closure = item;
        break;
      }
    }
    final opening =
        closure?.openingFloat ??
        (store.suggestedOpeningFloat > 0 ? store.suggestedOpeningFloat : 0);
    final theoretical = opening + cashIn - cashOut;
    final counted = closure?.counted;
    final difference = closure?.difference;

    final document = pw.Document(theme: _theme, title: 'Rapport de caisse');
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (context) => context.pageNumber == 1
            ? _pageHeader(settings, 'CAISSE', formatDate(date), date)
            : pw.SizedBox(),
        footer: (context) => _footer(settings),
        build: (context) => [
          pw.SizedBox(height: 14),
          pw.Row(
            children: [
              _statBox('Fond de caisse', _money(opening, settings), _primary),
              pw.SizedBox(width: 6),
              _statBox('Entrées espèces', _money(cashIn, settings), _green),
              pw.SizedBox(width: 6),
              _statBox('Dépenses', _money(cashOut, settings), _rose),
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Row(
            children: [
              _statBox('Théorique', _money(theoretical, settings), _primary),
              pw.SizedBox(width: 6),
              _statBox(
                'Compté',
                counted == null ? 'Non clôturée' : _money(counted, settings),
                _muted,
              ),
              pw.SizedBox(width: 6),
              _statBox(
                'Écart',
                difference == null ? '-' : _money(difference, settings),
                difference == null || difference >= 0 ? _green : _rose,
              ),
            ],
          ),
          pw.SizedBox(height: 16),
          _text('Détail par moyen de paiement', size: 10, bold: true),
          pw.SizedBox(height: 4),
          _simpleTable(
            ['Moyen', 'Montant'],
            [
              for (final entry in methods.entries)
                if (entry.value != 0)
                  [entry.key.label, _money(entry.value, settings)],
            ],
            flex: [4, 2],
          ),
          pw.SizedBox(height: 14),
          _text('Encaissements (${payments.length})', size: 10, bold: true),
          pw.SizedBox(height: 4),
          _simpleTable(
            ['Heure / Client', 'Activité', 'Mode', 'Montant'],
            [
              for (final payment in payments)
                [
                  '${formatTime(payment.date)} • ${payment.clientName}',
                  payment.sourceType.label,
                  payment.method.label,
                  _money(payment.amount, settings),
                ],
            ],
            flex: [5, 2, 2, 2],
          ),
          pw.SizedBox(height: 14),
          _text('Dépenses (${expenses.length})', size: 10, bold: true),
          pw.SizedBox(height: 4),
          _simpleTable(
            ['Libellé', 'Catégorie', 'Montant'],
            [
              for (final expense in expenses)
                [
                  expense.label,
                  expense.category.label,
                  _money(expense.amount, settings),
                ],
            ],
            flex: [5, 2, 2],
          ),
          if (closure != null && closure.note.trim().isNotEmpty) ...[
            pw.SizedBox(height: 12),
            _text('Note de clôture', size: 8, color: _muted, bold: true),
            _text(closure.note, size: 8.5),
          ],
          pw.SizedBox(height: 24),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _text('Caissier / clôturé par', size: 8, color: _muted),
              _text('Pour ${settings.companyName}', size: 8, color: _muted),
            ],
          ),
        ],
      ),
    );
    return document.save();
  }

  static Future<void> printCashReport({
    required AppStore store,
    required DateTime date,
  }) => _preview(
    'Caisse ${formatDate(date)}',
    () => buildCashReport(store: store, date: date),
  );

  // -------------------------------------------------------------------------
  // Journal d'activité
  // -------------------------------------------------------------------------

  static Future<Uint8List> buildAuditReport({
    required List<AuditEntry> entries,
    required AppSettings settings,
    required DateTime start,
    required DateTime end,
  }) async {
    final document = pw.Document(theme: _theme, title: 'Journal d’activité');
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (context) => context.pageNumber == 1
            ? _pageHeader(settings, 'JOURNAL', formatPeriod(start, end), end)
            : pw.SizedBox(),
        footer: (context) => _footer(settings),
        build: (context) => [
          pw.SizedBox(height: 12),
          _text('Journal d’activité', size: 16, bold: true),
          _text(
            '${entries.length} action(s) • ${formatPeriod(start, end)}',
            size: 8.5,
            color: _muted,
          ),
          pw.SizedBox(height: 10),
          _simpleTable(
            ['Date', 'Utilisateur', 'Module', 'Action', 'Détails'],
            [
              for (final entry in entries.take(250))
                [
                  formatDateTime(entry.date),
                  entry.userName,
                  entry.module,
                  entry.action,
                  entry.details,
                ],
            ],
            flex: [2.2, 1.8, 1.4, 1.8, 4.5],
          ),
        ],
      ),
    );
    return document.save();
  }

  static Future<void> printAuditReport({
    required List<AuditEntry> entries,
    required AppSettings settings,
    required DateTime start,
    required DateTime end,
  }) => _preview(
    'Journal ${formatDate(start)} - ${formatDate(end)}',
    () => buildAuditReport(
      entries: entries,
      settings: settings,
      start: start,
      end: end,
    ),
  );

  // -------------------------------------------------------------------------
  // Brevet de fin de formation
  // -------------------------------------------------------------------------

  static Uint8List? _photoBytes(String value) {
    final raw = value.trim();
    if (raw.isEmpty) return null;
    final comma = raw.indexOf(',');
    final data = raw.startsWith('data:') && comma >= 0
        ? raw.substring(comma + 1)
        : raw;
    try {
      return base64Decode(data);
    } catch (_) {
      return null;
    }
  }

  static Future<Uint8List> buildCertificate({
    required Enrollment enrollment,
    required Training training,
    required TrainingCertificate certificate,
    required AppSettings settings,
  }) async {
    final logoData = await rootBundle.load('assets/visionx-mark.png');
    final logo = pw.MemoryImage(logoData.buffer.asUint8List());
    final fullName = enrollment.studentName.trim().isEmpty
        ? 'Apprenant'
        : enrollment.studentName.trim();
    final verifyUrl =
        '${settings.certificateVerificationUrl}?code=${Uri.encodeQueryComponent(certificate.code)}';
    final percent = (certificate.score / 20 * 100)
        .round()
        .clamp(0, 100)
        .toInt();
    final mention = certificate.mention.trim().isEmpty
        ? AppStore.mentionForScore(certificate.score)
        : certificate.mention.trim();
    final sessionYear =
        training.startDate?.year ??
        training.endDate?.year ??
        certificate.issuedAt.year;
    final section = training.certificateSection.trim().isEmpty
        ? training.category.label
        : training.certificateSection.trim();
    final option = training.certificateOption.trim().isEmpty
        ? (training.level.trim().isEmpty
              ? training.title.trim()
              : training.level.trim())
        : training.certificateOption.trim();
    final city = training.certificateCity.trim().isNotEmpty
        ? training.certificateCity.trim()
        : (settings.address.trim().isEmpty
              ? 'Kinshasa'
              : settings.address.split(',').first.trim());
    final trainerName = training.trainer.trim().isEmpty
        ? 'Le formateur'
        : training.trainer.trim();
    final signatoryName = training.signatoryName.trim().isEmpty
        ? settings.companyName
        : training.signatoryName.trim();
    final counterName = training.counterSignatoryName.trim();
    final counterTitle = training.counterSignatoryTitle.trim().isEmpty
        ? 'Responsable Pédagogique'
        : training.counterSignatoryTitle.trim();
    final contactLine = [
      settings.address.trim(),
      settings.phone.trim(),
      settings.email.trim(),
      settings.website.trim(),
    ].where((value) => value.isNotEmpty).join(' • ');

    pw.MemoryImage? photo;
    final photoBytes = _photoBytes(enrollment.photoData);
    if (photoBytes != null) {
      try {
        photo = pw.MemoryImage(photoBytes);
      } catch (_) {
        photo = null;
      }
    }

    final document = pw.Document(
      theme: _theme,
      title: '${training.certificateHeading} - $fullName',
    );

    pw.Widget check(String label, bool active) => pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Container(
          width: 9,
          height: 9,
          alignment: pw.Alignment.center,
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: _ink, width: 0.7),
          ),
          child: active
              ? _text('X', size: 7, bold: true, color: _deepBlue)
              : pw.SizedBox(),
        ),
        pw.SizedBox(width: 3),
        _text(label, size: 8, bold: active, color: active ? _deepBlue : _muted),
      ],
    );

    pw.Widget under(
      String value, {
      double? width,
      double size = 10,
      bool bold = true,
      PdfColor color = _ink,
    }) => pw.Container(
      width: width,
      padding: const pw.EdgeInsets.only(bottom: 1),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _ink, width: 0.7)),
      ),
      child: _text(
        value.trim().isEmpty ? ' ' : value.trim(),
        size: size,
        bold: bold,
        color: color,
        align: pw.TextAlign.center,
        maxLines: 1,
      ),
    );

    pw.Widget boxes(String value, {double width = 11, double height = 16}) =>
        pw.Row(
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            for (final char in value.split(''))
              pw.Container(
                width: width,
                height: height,
                margin: const pw.EdgeInsets.only(right: 1.5),
                alignment: pw.Alignment.center,
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: _ink, width: 0.7),
                  color: PdfColors.white,
                ),
                child: _text(
                  char.trim().isEmpty ? ' ' : char,
                  size: 9,
                  bold: true,
                  color: _deepBlue,
                  align: pw.TextAlign.center,
                ),
              ),
          ],
        );

    pw.Widget dateBoxes(DateTime? date) {
      final day = date == null ? '  ' : date.day.toString().padLeft(2, '0');
      final month = date == null ? '  ' : date.month.toString().padLeft(2, '0');
      final year = date == null ? '    ' : date.year.toString();
      return pw.Row(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          boxes(day),
          _text(' / ', size: 9, bold: true, color: _muted),
          boxes(month),
          _text(' / ', size: 9, bold: true, color: _muted),
          boxes(year),
        ],
      );
    }

    pw.Widget signature(String name, String role) => pw.Column(
      children: [
        _text(
          role.toUpperCase(),
          size: 6.2,
          bold: true,
          color: _muted,
          align: pw.TextAlign.center,
          maxLines: 1,
        ),
        pw.SizedBox(height: 20),
        pw.Container(height: 0.7, color: _ink),
        pw.SizedBox(height: 2),
        _text(
          name.trim().isEmpty ? ' ' : name.trim(),
          size: 8.3,
          bold: true,
          align: pw.TextAlign.center,
          maxLines: 1,
        ),
      ],
    );

    pw.Widget photoBox() => pw.Column(
      children: [
        pw.Container(
          width: 82,
          height: 102,
          padding: const pw.EdgeInsets.all(3),
          decoration: pw.BoxDecoration(
            color: PdfColors.white,
            border: pw.Border.all(color: _ink, width: 0.8),
          ),
          child: photo == null
              ? pw.Center(
                  child: _text(
                    'PHOTO',
                    size: 7,
                    bold: true,
                    color: _muted,
                    align: pw.TextAlign.center,
                  ),
                )
              : pw.Image(photo, width: 76, height: 96, fit: pw.BoxFit.cover),
        ),
        pw.SizedBox(height: 2),
        _text(
          'LE(LA) TITULAIRE',
          size: 5.8,
          bold: true,
          color: _muted,
          align: pw.TextAlign.center,
          maxLines: 1,
        ),
      ],
    );

    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(16),
        build: (context) => pw.Container(
          padding: const pw.EdgeInsets.all(6),
          decoration: pw.BoxDecoration(
            color: _paper,
            border: pw.Border.all(color: _night, width: 2.4),
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: pw.Container(
            padding: const pw.EdgeInsets.symmetric(
              horizontal: 22,
              vertical: 12,
            ),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _electric, width: 0.9),
              borderRadius: pw.BorderRadius.circular(2),
            ),
            child: pw.Stack(
              children: [
                pw.Positioned(
                  top: 120,
                  left: 250,
                  child: pw.Opacity(
                    opacity: 0.045,
                    child: pw.Image(logo, width: 300, height: 300),
                  ),
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Container(
                          width: 54,
                          height: 54,
                          padding: const pw.EdgeInsets.all(4),
                          decoration: pw.BoxDecoration(
                            color: _night,
                            borderRadius: pw.BorderRadius.circular(12),
                          ),
                          child: pw.Image(logo, fit: pw.BoxFit.contain),
                        ),
                        pw.SizedBox(width: 12),
                        pw.Expanded(
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.center,
                            children: [
                              _text(
                                settings.companyName.toUpperCase(),
                                size: 19,
                                bold: true,
                                color: _deepBlue,
                                align: pw.TextAlign.center,
                                maxLines: 1,
                              ),
                              _text(
                                'CENTRE DE FORMATION PROFESSIONNELLE',
                                size: 8,
                                bold: true,
                                color: _electric,
                                align: pw.TextAlign.center,
                                maxLines: 1,
                              ),
                              if (settings.slogan.trim().isNotEmpty)
                                _text(
                                  settings.slogan,
                                  size: 7.2,
                                  color: _muted,
                                  align: pw.TextAlign.center,
                                  maxLines: 1,
                                ),
                              if (contactLine.isNotEmpty)
                                _text(
                                  contactLine,
                                  size: 6.6,
                                  color: _muted,
                                  align: pw.TextAlign.center,
                                  maxLines: 1,
                                ),
                            ],
                          ),
                        ),
                        pw.SizedBox(width: 12),
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            _text(
                              'N° ${certificate.number}',
                              size: 8,
                              bold: true,
                              color: _deepBlue,
                              align: pw.TextAlign.right,
                              maxLines: 1,
                            ),
                            _text(
                              'Délivré le ${formatDate(certificate.issuedAt)}',
                              size: 7,
                              color: _muted,
                              align: pw.TextAlign.right,
                              maxLines: 1,
                            ),
                            _text(
                              'Code : ${certificate.code}',
                              size: 7.4,
                              bold: true,
                              color: _electric,
                              align: pw.TextAlign.right,
                              maxLines: 1,
                            ),
                          ],
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 7),
                    pw.Container(height: 2, color: _electric),
                    pw.SizedBox(height: 5),
                    if (certificate.revoked)
                      pw.Container(
                        margin: const pw.EdgeInsets.only(bottom: 4),
                        padding: const pw.EdgeInsets.symmetric(
                          vertical: 3,
                          horizontal: 8,
                        ),
                        decoration: pw.BoxDecoration(
                          color: _rose,
                          borderRadius: pw.BorderRadius.circular(3),
                        ),
                        child: _text(
                          'BREVET RÉVOQUÉ${certificate.revokedReason.trim().isEmpty ? '' : ' — ${certificate.revokedReason.trim()}'}',
                          size: 8,
                          bold: true,
                          color: PdfColors.white,
                          align: pw.TextAlign.center,
                        ),
                      ),
                    pw.Text(
                      _clean(training.certificateHeading.toUpperCase()),
                      maxLines: 1,
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: 22,
                        fontWeight: pw.FontWeight.bold,
                        color: _deepBlue,
                        letterSpacing: 1.3,
                      ),
                    ),
                    pw.SizedBox(height: 1),
                    _text(
                      'CERTIFICAT DE FIN DE FORMATION • VISIONX',
                      size: 7.2,
                      color: _muted,
                      bold: true,
                      align: pw.TextAlign.center,
                      maxLines: 1,
                    ),
                    pw.SizedBox(height: 5),
                    _text(
                      'Vu le règlement pédagogique et le procès-verbal d’évaluation de la formation ;',
                      size: 8,
                      color: _ink,
                      align: pw.TextAlign.center,
                      maxLines: 1,
                    ),
                    _text(
                      'Vu le registre des brevets et le code de vérification en ligne ;',
                      size: 8,
                      color: _ink,
                      align: pw.TextAlign.center,
                      maxLines: 1,
                    ),
                    pw.SizedBox(height: 5),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      children: [
                        _text(
                          'ATTESTONS QUE',
                          size: 8.5,
                          bold: true,
                          color: _muted,
                        ),
                        pw.SizedBox(width: 12),
                        check('LE NOM', enrollment.gender != Gender.femme),
                        pw.SizedBox(width: 10),
                        check('LA NOMMÉE', enrollment.gender == Gender.femme),
                      ],
                    ),
                    pw.SizedBox(height: 2),
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        _text(
                          'NOM COMPLET',
                          size: 7.8,
                          bold: true,
                          color: _muted,
                        ),
                        pw.SizedBox(width: 8),
                        pw.Expanded(
                          child: under(
                            fullName.toUpperCase(),
                            size: 15,
                            color: _night,
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 5),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      children: [
                        _text('NÉ(E) À', size: 7.8, bold: true, color: _muted),
                        pw.SizedBox(width: 5),
                        under(
                          enrollment.birthPlace,
                          width: 170,
                          size: 9,
                          color: _ink,
                        ),
                        pw.SizedBox(width: 9),
                        _text('LE', size: 7.8, bold: true, color: _muted),
                        pw.SizedBox(width: 5),
                        dateBoxes(enrollment.birthDate),
                      ],
                    ),
                    pw.SizedBox(height: 6),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 5,
                      ),
                      decoration: pw.BoxDecoration(
                        color: PdfColors.white,
                        border: pw.Border.all(color: _line, width: 0.7),
                        borderRadius: pw.BorderRadius.circular(5),
                      ),
                      child: pw.Column(
                        children: [
                          _text(
                            'A PARTICIPÉ À LA SESSION $sessionYear DE LA FORMATION',
                            size: 8,
                            bold: true,
                            color: _muted,
                            align: pw.TextAlign.center,
                            maxLines: 1,
                          ),
                          _text(
                            training.title,
                            size: 11.5,
                            bold: true,
                            color: _electric,
                            align: pw.TextAlign.center,
                            maxLines: 1,
                          ),
                          pw.SizedBox(height: 2),
                          pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.center,
                            children: [
                              _text(
                                'ET A OBTENU',
                                size: 8,
                                bold: true,
                                color: _ink,
                              ),
                              pw.SizedBox(width: 7),
                              boxes(percent.toString(), width: 14, height: 18),
                              pw.SizedBox(width: 5),
                              _text(
                                '% POUR CENT',
                                size: 8,
                                bold: true,
                                color: _ink,
                              ),
                              pw.SizedBox(width: 12),
                              _text(
                                'NOTE ${certificate.score.toStringAsFixed(2)}/20 • MENTION ${mention.toUpperCase()} • ASSIDUITÉ ${certificate.attendancePercent} %',
                                size: 7,
                                color: _muted,
                                maxLines: 1,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(height: 5),
                    _text(
                      'EN FOI DE QUOI, LUI EST DÉLIVRÉ LE PRÉSENT ${training.certificateHeading.toUpperCase()}.',
                      size: 8,
                      color: _ink,
                      align: pw.TextAlign.center,
                      maxLines: 1,
                    ),
                    pw.SizedBox(height: 5),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      children: [
                        _text('SECTION', size: 7.8, bold: true, color: _muted),
                        pw.SizedBox(width: 5),
                        under(section, width: 150, size: 9, color: _ink),
                        pw.SizedBox(width: 20),
                        _text('OPTION', size: 7.8, bold: true, color: _muted),
                        pw.SizedBox(width: 5),
                        under(option, width: 190, size: 9, color: _ink),
                      ],
                    ),
                    pw.SizedBox(height: 5),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      children: [
                        _text(
                          'DÉLIVRÉ À',
                          size: 7.8,
                          bold: true,
                          color: _muted,
                        ),
                        pw.SizedBox(width: 5),
                        under(city, width: 155, size: 9, color: _ink),
                        pw.SizedBox(width: 9),
                        _text('LE', size: 7.8, bold: true, color: _muted),
                        pw.SizedBox(width: 5),
                        dateBoxes(certificate.issuedAt),
                      ],
                    ),
                    pw.SizedBox(height: 8),
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Column(
                          children: [
                            pw.Container(
                              padding: const pw.EdgeInsets.all(3),
                              decoration: pw.BoxDecoration(
                                color: PdfColors.white,
                                border: pw.Border.all(color: _line, width: 0.7),
                                borderRadius: pw.BorderRadius.circular(3),
                              ),
                              child: pw.BarcodeWidget(
                                barcode: pw.Barcode.qrCode(),
                                data: verifyUrl,
                                width: 46,
                                height: 46,
                                color: _night,
                                drawText: false,
                              ),
                            ),
                            pw.SizedBox(height: 2),
                            _text(
                              'VÉRIFICATION',
                              size: 5.8,
                              bold: true,
                              color: _electric,
                              align: pw.TextAlign.center,
                              maxLines: 1,
                            ),
                          ],
                        ),
                        pw.SizedBox(width: 12),
                        pw.Expanded(
                          child: pw.Row(
                            children: [
                              pw.Expanded(
                                child: signature(
                                  trainerName,
                                  training.trainerTitle,
                                ),
                              ),
                              pw.SizedBox(width: 10),
                              pw.Expanded(
                                child: signature(counterName, counterTitle),
                              ),
                              pw.SizedBox(width: 10),
                              pw.Expanded(
                                child: signature(
                                  signatoryName,
                                  training.signatoryTitle,
                                ),
                              ),
                            ],
                          ),
                        ),
                        pw.SizedBox(width: 12),
                        photoBox(),
                      ],
                    ),
                    pw.SizedBox(height: 6),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: pw.BoxDecoration(
                        color: _night,
                        borderRadius: pw.BorderRadius.circular(3),
                      ),
                      child: pw.Row(
                        children: [
                          _text(
                            'N° DE SÉRIE : ${certificate.number}',
                            size: 7.3,
                            bold: true,
                            color: PdfColors.white,
                            maxLines: 1,
                          ),
                          pw.Spacer(),
                          _text(
                            'CODE DE VÉRIFICATION : ${certificate.code}',
                            size: 7.3,
                            bold: true,
                            color: PdfColors.white,
                            maxLines: 1,
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    _text(
                      'N.B. : Ce brevet est vérifiable en ligne à l’adresse ${settings.certificateVerificationUrl} • Sans signature et QR code valide, aucun duplicata ne sera délivré. Document généré et archivé par VisionX.',
                      size: 6.1,
                      color: _muted,
                      align: pw.TextAlign.center,
                      maxLines: 2,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return document.save();
  }

  static Future<void> printCertificate({
    required Enrollment enrollment,
    required Training training,
    required TrainingCertificate certificate,
    required AppSettings settings,
  }) => _preview(
    'Brevet - ${enrollment.studentName}',
    () => buildCertificate(
      enrollment: enrollment,
      training: training,
      certificate: certificate,
      settings: settings,
    ),
  );

  // -------------------------------------------------------------------------
  // Carte de membre du personnel
  // -------------------------------------------------------------------------

  static Future<Uint8List> buildMemberCard({
    required AppUser user,
    required AppSettings settings,
    DateTime? issuedAt,
  }) async {
    final logoData = await rootBundle.load('assets/visionx-mark.png');
    final logo = pw.MemoryImage(logoData.buffer.asUint8List());
    pw.MemoryImage? photo;
    final photoBytes = _photoBytes(user.photoData);
    if (photoBytes != null) {
      try {
        photo = pw.MemoryImage(photoBytes);
      } catch (_) {
        photo = null;
      }
    }

    final issued = issuedAt ?? DateTime.now();
    final expires = DateTime(issued.year + 1, issued.month, issued.day);
    final fullName = user.name.trim().isEmpty ? 'Membre' : user.name.trim();
    final position = user.jobTitle.trim().isEmpty
        ? user.role.defaultJobTitle
        : user.jobTitle.trim();
    final department = user.department.trim().isEmpty
        ? user.role.defaultDepartment
        : user.department.trim();
    final matricule = user.matricule.trim().isEmpty
        ? 'VX-${user.createdAt.year}-001'
        : user.matricule.trim();
    final employeePhone = user.phone.trim();
    final address = settings.address.trim();
    final phone = settings.phone.trim();
    final email = settings.email.trim();
    final website = settings.website.trim();
    final qrData = [
      'BEGIN:VCARD',
      'VERSION:3.0',
      'FN:$fullName',
      'ORG:${settings.companyName}',
      'TITLE:$position',
      'NOTE:Matricule $matricule - $department',
      if (employeePhone.isNotEmpty) 'TEL:$employeePhone',
      if (email.isNotEmpty) 'EMAIL:$email',
      'END:VCARD',
    ].join('\n');

    const cardBg = PdfColor.fromInt(0xFF050B18);
    const cardPanel = PdfColor.fromInt(0xFF0B1D3A);
    const cardPanelSoft = PdfColor.fromInt(0xFF102A50);
    const cardBlue = PdfColor.fromInt(0xFF1469F5);
    const cardCyan = PdfColor.fromInt(0xFF63CCFF);
    const cardLine = PdfColor.fromInt(0xFF234A80);
    const cardText = PdfColor.fromInt(0xFFF4F8FF);
    const cardMuted = PdfColor.fromInt(0xFF9BB4D6);
    const cardWidth = 340.0;
    const cardHeight = 214.0;

    pw.Widget cardShell({required pw.Widget child}) => pw.Container(
      width: cardWidth,
      height: cardHeight,
      decoration: pw.BoxDecoration(
        color: cardBg,
        borderRadius: pw.BorderRadius.circular(13),
        border: pw.Border.all(color: cardLine, width: 0.9),
      ),
      child: child,
    );

    pw.Widget infoTile(String label, String value) => pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: pw.BoxDecoration(
        color: cardPanel,
        borderRadius: pw.BorderRadius.circular(5),
        border: pw.Border.all(color: cardLine, width: 0.5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _text(label, size: 4.1, bold: true, color: cardMuted, maxLines: 1),
          pw.SizedBox(height: 1.5),
          _text(value, size: 5.7, bold: true, color: cardText, maxLines: 1),
        ],
      ),
    );

    pw.Widget backLine(String label, String value) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 47,
            child: _text(
              label,
              size: 4.3,
              bold: true,
              color: cardMuted,
              maxLines: 1,
            ),
          ),
          pw.Expanded(
            child: _text(value, size: 5.5, color: cardText, maxLines: 2),
          ),
        ],
      ),
    );

    pw.Widget header({String? badge}) => pw.Row(
      children: [
        pw.Container(
          width: 24,
          height: 24,
          padding: const pw.EdgeInsets.all(3),
          decoration: pw.BoxDecoration(
            color: PdfColors.white,
            borderRadius: pw.BorderRadius.circular(5),
          ),
          child: pw.Image(logo, fit: pw.BoxFit.contain),
        ),
        pw.SizedBox(width: 6),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _text(
                settings.companyName.toUpperCase(),
                size: 10.2,
                bold: true,
                color: cardText,
                maxLines: 1,
              ),
              _text(
                'CARTE DE MEMBRE',
                size: 5,
                bold: true,
                color: cardCyan,
                maxLines: 1,
              ),
            ],
          ),
        ),
        if (badge != null) ...[
          pw.SizedBox(width: 6),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: pw.BoxDecoration(
              color: cardBlue,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: _text(
              badge,
              size: 4.8,
              bold: true,
              color: PdfColors.white,
              maxLines: 1,
            ),
          ),
        ],
      ],
    );

    pw.Widget frontCard() => cardShell(
      child: pw.Stack(
        children: [
          pw.Positioned(
            top: 0,
            right: 0,
            child: pw.Container(
              width: 120,
              height: 120,
              decoration: const pw.BoxDecoration(
                color: cardPanel,
                shape: pw.BoxShape.circle,
              ),
            ),
          ),
          pw.Positioned(
            top: 28,
            right: 28,
            child: pw.Container(
              width: 64,
              height: 64,
              decoration: const pw.BoxDecoration(
                color: cardPanelSoft,
                shape: pw.BoxShape.circle,
              ),
            ),
          ),
          pw.Positioned(
            bottom: 0,
            left: 0,
            child: pw.Container(
              width: 86,
              height: 86,
              decoration: const pw.BoxDecoration(
                color: PdfColor.fromInt(0xFF08162C),
                shape: pw.BoxShape.circle,
              ),
            ),
          ),
          pw.Positioned.fill(
            child: pw.Padding(
              padding: const pw.EdgeInsets.all(13),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  header(badge: 'MEMBRE'),
                  pw.SizedBox(height: 9),
                  pw.Expanded(
                    child: pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Expanded(
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              _text(
                                fullName.toUpperCase(),
                                size: 13.5,
                                bold: true,
                                color: cardText,
                                maxLines: 2,
                              ),
                              pw.SizedBox(height: 2),
                              _text(
                                position,
                                size: 7.2,
                                bold: true,
                                color: cardCyan,
                                maxLines: 2,
                              ),
                              pw.SizedBox(height: 3),
                              pw.Row(
                                children: [
                                  pw.Container(
                                    width: 4,
                                    height: 4,
                                    decoration: const pw.BoxDecoration(
                                      color: cardCyan,
                                      shape: pw.BoxShape.circle,
                                    ),
                                  ),
                                  pw.SizedBox(width: 4),
                                  pw.Expanded(
                                    child: _text(
                                      'Département : $department',
                                      size: 5.4,
                                      color: cardMuted,
                                      maxLines: 1,
                                    ),
                                  ),
                                ],
                              ),
                              pw.Spacer(),
                              pw.Row(
                                children: [
                                  pw.Expanded(
                                    child: infoTile('MATRICULE', matricule),
                                  ),
                                  pw.SizedBox(width: 4),
                                  pw.Expanded(
                                    child: infoTile(
                                      'DÉLIVRÉE LE',
                                      _clean(formatDate(issued)),
                                    ),
                                  ),
                                  pw.SizedBox(width: 4),
                                  pw.Expanded(
                                    child: infoTile(
                                      'EXPIRE LE',
                                      _clean(formatDate(expires)),
                                    ),
                                  ),
                                ],
                              ),
                              pw.SizedBox(height: 6),
                              pw.Row(
                                crossAxisAlignment: pw.CrossAxisAlignment.end,
                                children: [
                                  pw.Column(
                                    crossAxisAlignment:
                                        pw.CrossAxisAlignment.start,
                                    children: [
                                      _text(
                                        'Signature du titulaire',
                                        size: 4.4,
                                        color: cardMuted,
                                        maxLines: 1,
                                      ),
                                      pw.SizedBox(height: 8),
                                      pw.Container(
                                        width: 72,
                                        height: 0.6,
                                        color: cardMuted,
                                      ),
                                      pw.SizedBox(height: 2),
                                      _text(
                                        'Direction Générale',
                                        size: 4.7,
                                        bold: true,
                                        color: cardText,
                                        maxLines: 1,
                                      ),
                                    ],
                                  ),
                                  pw.Spacer(),
                                  _text(
                                    'Innover - Développer - Réussir',
                                    size: 4.5,
                                    color: cardCyan,
                                    align: pw.TextAlign.right,
                                    maxLines: 1,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        pw.SizedBox(width: 8),
                        pw.Column(
                          mainAxisSize: pw.MainAxisSize.min,
                          children: [
                            pw.Container(
                              width: 70,
                              height: 90,
                              padding: const pw.EdgeInsets.all(2.5),
                              decoration: pw.BoxDecoration(
                                color: PdfColors.white,
                                borderRadius: pw.BorderRadius.circular(5),
                                border: pw.Border.all(
                                  color: cardCyan,
                                  width: 0.8,
                                ),
                              ),
                              child: photo == null
                                  ? pw.Container(
                                      color: cardPanelSoft,
                                      alignment: pw.Alignment.center,
                                      child: _text(
                                        'PHOTO\nPASSEPORT',
                                        size: 5,
                                        bold: true,
                                        color: cardMuted,
                                        align: pw.TextAlign.center,
                                        maxLines: 2,
                                      ),
                                    )
                                  : pw.Image(
                                      photo,
                                      width: 65,
                                      height: 85,
                                      fit: pw.BoxFit.cover,
                                    ),
                            ),
                            pw.SizedBox(height: 4),
                            pw.Container(
                              width: 45,
                              height: 45,
                              padding: const pw.EdgeInsets.all(3),
                              decoration: pw.BoxDecoration(
                                color: PdfColors.white,
                                borderRadius: pw.BorderRadius.circular(5),
                              ),
                              child: pw.BarcodeWidget(
                                barcode: pw.Barcode.qrCode(),
                                data: qrData,
                                width: 39,
                                height: 39,
                                color: cardBg,
                                drawText: false,
                              ),
                            ),
                            pw.SizedBox(height: 2),
                            _text(
                              'SCAN MEMBRE',
                              size: 4.1,
                              bold: true,
                              color: cardMuted,
                              maxLines: 1,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    pw.Widget backCard() => cardShell(
      child: pw.Stack(
        children: [
          pw.Positioned(
            top: 0,
            right: 0,
            child: pw.Container(
              width: 118,
              height: 118,
              decoration: const pw.BoxDecoration(
                color: cardPanel,
                shape: pw.BoxShape.circle,
              ),
            ),
          ),
          pw.Positioned(
            bottom: 0,
            left: 0,
            child: pw.Container(
              width: 90,
              height: 90,
              decoration: const pw.BoxDecoration(
                color: PdfColor.fromInt(0xFF08162C),
                shape: pw.BoxShape.circle,
              ),
            ),
          ),
          pw.Positioned.fill(
            child: pw.Padding(
              padding: const pw.EdgeInsets.all(13),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  header(badge: 'AUTHENTIQUE'),
                  pw.SizedBox(height: 8),
                  _text(
                    'CONTACT & INFORMATIONS',
                    size: 6,
                    bold: true,
                    color: cardCyan,
                    maxLines: 1,
                  ),
                  pw.SizedBox(height: 5),
                  if (address.isNotEmpty)
                    backLine('SIÈGE SOCIAL', address),
                  if (phone.isNotEmpty) backLine('TÉLÉPHONE', phone),
                  if (email.isNotEmpty) backLine('E-MAIL', email),
                  if (website.isNotEmpty) backLine('SITE WEB', website),
                  if (employeePhone.isNotEmpty)
                    backLine('TITULAIRE', employeePhone),
                  pw.SizedBox(height: 4),
                  pw.Container(
                    padding: const pw.EdgeInsets.all(7),
                    decoration: pw.BoxDecoration(
                      color: cardPanel,
                      borderRadius: pw.BorderRadius.circular(6),
                      border: pw.Border.all(color: cardLine, width: 0.6),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        _text(
                          'CONDITIONS D’UTILISATION',
                          size: 5,
                          bold: true,
                          color: cardCyan,
                          maxLines: 1,
                        ),
                        pw.SizedBox(height: 2),
                        _text(
                          'Cette carte est strictement personnelle. Elle doit être présentée sur demande. En cas de perte ou de vol, contactez immédiatement la Direction Générale de VisionX.',
                          size: 5,
                          color: cardText,
                          maxLines: 3,
                        ),
                      ],
                    ),
                  ),
                  pw.Spacer(),
                  pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            _text(
                              'Le Directeur Général',
                              size: 4.6,
                              color: cardMuted,
                              maxLines: 1,
                            ),
                            pw.SizedBox(height: 12),
                            pw.Container(
                              width: 74,
                              height: 0.6,
                              color: cardMuted,
                            ),
                          ],
                        ),
                      ),
                      pw.Container(
                        width: 66,
                        height: 34,
                        alignment: pw.Alignment.center,
                        decoration: pw.BoxDecoration(
                          color: cardPanel,
                          borderRadius: pw.BorderRadius.circular(4),
                          border: pw.Border.all(color: cardBlue, width: 0.7),
                        ),
                        child: _text(
                          'VISIONX\nDIRECTION GÉNÉRALE',
                          size: 4.1,
                          bold: true,
                          color: cardCyan,
                          align: pw.TextAlign.center,
                          maxLines: 2,
                        ),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 5),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: pw.BoxDecoration(
                      color: cardBlue,
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Row(
                      children: [
                        _text(
                          '${settings.companyName} - Innover pour grandir',
                          size: 4.6,
                          bold: true,
                          color: PdfColors.white,
                          maxLines: 1,
                        ),
                        pw.Spacer(),
                        _text(
                          matricule,
                          size: 4.6,
                          bold: true,
                          color: PdfColors.white,
                          maxLines: 1,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    final document = pw.Document(
      theme: _theme,
      title: 'Carte de membre - $fullName',
    );
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => pw.Column(
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              children: [
                pw.Container(
                  width: 28,
                  height: 28,
                  padding: const pw.EdgeInsets.all(4),
                  decoration: pw.BoxDecoration(
                    color: _night,
                    borderRadius: pw.BorderRadius.circular(7),
                  ),
                  child: pw.Image(logo, fit: pw.BoxFit.contain),
                ),
                pw.SizedBox(width: 8),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _text(
                      'CARTE DE MEMBRE',
                      size: 13,
                      bold: true,
                      color: _deepBlue,
                      maxLines: 1,
                    ),
                    _text(
                      '$fullName - $matricule',
                      size: 7,
                      color: _muted,
                      maxLines: 1,
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Expanded(
              child: pw.Center(
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.center,
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Column(
                      children: [
                        _text(
                          'RECTO',
                          size: 7,
                          bold: true,
                          color: _muted,
                          maxLines: 1,
                        ),
                        pw.SizedBox(height: 5),
                        frontCard(),
                      ],
                    ),
                    pw.SizedBox(width: 26),
                    pw.Column(
                      children: [
                        _text(
                          'VERSO',
                          size: 7,
                          bold: true,
                          color: _muted,
                          maxLines: 1,
                        ),
                        pw.SizedBox(height: 5),
                        backCard(),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 6,
              ),
              decoration: pw.BoxDecoration(
                color: _soft,
                borderRadius: pw.BorderRadius.circular(4),
                border: pw.Border.all(color: _line, width: 0.6),
              ),
              child: _text(
                'Carte de membre $fullName - $matricule • Document interne ${settings.companyName} • Imprimer sur papier cartonné ou support PVC puis découper le long des contours.',
                size: 6.5,
                color: _muted,
                align: pw.TextAlign.center,
                maxLines: 2,
              ),
            ),
          ],
        ),
      ),
    );
    return document.save();
  }

  static Future<void> printMemberCard({
    required AppUser user,
    required AppSettings settings,
  }) => _preview(
    'Carte de membre - ${user.name}',
    () => buildMemberCard(user: user, settings: settings),
  );
}
