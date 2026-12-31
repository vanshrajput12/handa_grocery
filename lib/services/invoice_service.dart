import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/config/store_info.dart';

/// Fonts that include the rupee sign. null when they could not be loaded.
class _Fonts {
  const _Fonts({this.regular, this.bold});

  final pw.Font? regular;
  final pw.Font? bold;

  bool get loaded => regular != null && bold != null;
}

/// One product row of the invoice.
class _Line {
  const _Line(this.name, this.price, this.quantity, this.total);

  final String name;
  final double price;
  final int quantity;
  final double total;
}

/// Builds the PDF invoice of an order from its real data.
class InvoiceService {
  const InvoiceService._();

  static final PdfColor _green = PdfColor.fromInt(0xFF248A52);
  static final PdfColor _deepGreen = PdfColor.fromInt(0xFF14573A);
  static final PdfColor _light = PdfColor.fromInt(0xFFEAF6ED);
  static final PdfColor _text = PdfColor.fromInt(0xFF25352A);
  static final PdfColor _grey = PdfColor.fromInt(0xFF6B756D);
  static final PdfColor _rule = PdfColor.fromInt(0xFFDDE9DE);

  // ============================================================
  // PUBLIC
  // ============================================================

  static String _shortId(String orderId) {
    if (orderId.length <= 8) return orderId.toUpperCase();
    return orderId.substring(0, 8).toUpperCase();
  }

  /// Same number every time for the same order, for example
  /// INV-20261230-AB12CD34.
  static String invoiceNumber(String orderId, Map<String, dynamic> order) {
    final DateTime? created = _date(order['createdAt']);

    final String day = created == null
        ? ''
        : '${created.year}${_two(created.month)}${_two(created.day)}-';

    return 'INV-$day${_shortId(orderId)}';
  }

  static String fileName(String orderId) => 'Invoice-${_shortId(orderId)}.pdf';

  /// Opens the phone's share sheet (save to Files / Drive, WhatsApp, ...).
  static Future<void> share(Uint8List bytes, String orderId) {
    return Printing.sharePdf(bytes: bytes, filename: fileName(orderId));
  }

  /// Opens a preview with Print and Save as PDF.
  static Future<void> preview(Uint8List bytes, String orderId) async {
    await Printing.layoutPdf(
      name: fileName(orderId),
      onLayout: (format) async => bytes,
    );
  }

  // ============================================================
  // BUILD THE PDF
  // ============================================================

  static Future<Uint8List> build({
    required String orderId,
    required Map<String, dynamic> order,
  }) async {
    final _Fonts fonts = await _loadFonts();

    // Without the font, the rupee sign cannot be drawn: write "Rs." instead.
    final String symbol = fonts.loaded ? '₹' : 'Rs. ';
    String money(double value) => '$symbol${_amount(value)}';

    final Map<String, dynamic> address = _map(order['deliveryAddress']);
    final List<_Line> lines = _lines(order['items']);

    // Money
    final double itemsSum = lines.fold<double>(0, (sum, l) => sum + l.total);
    final double subtotal =
    order['itemsTotal'] != null ? _num(order['itemsTotal']) : itemsSum;
    final double total =
    order['totalAmount'] != null ? _num(order['totalAmount']) : subtotal;

    final bool hasDeliveryField = order.containsKey('deliveryCharge');
    final double derived = total - subtotal;
    final double delivery = hasDeliveryField
        ? _num(order['deliveryCharge'])
        : (derived > 0.009 ? derived : 0);
    final bool showDelivery = hasDeliveryField || delivery > 0;
    final double discount = _num(order['discountAmount']);

    // Customer
    final String customer = _str(address['name']).isNotEmpty
        ? _str(address['name'])
        : _str(order['userEmail'], 'Customer');
    final String phone = _str(address['phone']);

    final String cityState = [
      _str(address['city']),
      _str(address['state']),
    ].where((p) => p.isNotEmpty).join(', ');
    final String pin = _str(address['pincode']);
    final List<String> addressLines = [
      _str(address['address']),
      [cityState, pin].where((p) => p.isNotEmpty).join(' - '),
    ].where((p) => p.isNotEmpty).toList();

    // Order
    final DateTime? placed = _date(order['createdAt']);
    final DateTime? paidOn = _date(order['paidAt']);
    final String status = _str(order['orderStatus'], 'Order Placed');
    final String method = _str(order['paymentMethod'], '-');
    final String payment = _str(order['paymentStatus'], '-');
    final String number = invoiceNumber(orderId, order);

    // Store
    final List<String> storeLines = [
      if (StoreInfo.address.trim().isNotEmpty) StoreInfo.address.trim(),
      if (StoreInfo.phone.trim().isNotEmpty) 'Phone: ${StoreInfo.phone.trim()}',
      if (StoreInfo.email.trim().isNotEmpty) 'Email: ${StoreInfo.email.trim()}',
      if (StoreInfo.gstin.trim().isNotEmpty) 'GSTIN: ${StoreInfo.gstin.trim()}',
    ];

    final pw.ThemeData? theme = fonts.loaded
        ? pw.ThemeData.withFont(base: fonts.regular!, bold: fonts.bold!)
        : null;

    final pw.Document document = pw.Document(
      title: 'Invoice $number',
      author: StoreInfo.name,
      theme: theme,
    );

    document.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          theme: theme,
        ),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 8),
          child: pw.Text(
            '${StoreInfo.name} | Page ${context.pageNumber} of '
                '${context.pagesCount}',
            style: pw.TextStyle(fontSize: 8.5, color: _grey),
          ),
        ),
        build: (context) => [
          // HEADER
          pw.Container(
            padding: const pw.EdgeInsets.all(20),
            decoration: pw.BoxDecoration(
              color: _green,
              borderRadius: pw.BorderRadius.circular(14),
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        StoreInfo.name,
                        style: pw.TextStyle(
                          fontSize: 22,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Fresh essentials, delivered',
                        style: pw.TextStyle(fontSize: 9.5, color: _light),
                      ),
                      if (storeLines.isNotEmpty) pw.SizedBox(height: 8),
                      ...storeLines.map(
                            (line) => pw.Padding(
                          padding: const pw.EdgeInsets.only(bottom: 2),
                          child: pw.Text(
                            line,
                            style: pw.TextStyle(
                              fontSize: 9,
                              color: PdfColors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(width: 16),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'INVOICE',
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                    pw.SizedBox(height: 6),
                    pw.Text(
                      number,
                      style: pw.TextStyle(fontSize: 10, color: PdfColors.white),
                    ),
                    if (placed != null)
                      pw.Text(
                        _formatDate(placed),
                        style: pw.TextStyle(fontSize: 9.5, color: _light),
                      ),
                  ],
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 18),

          // BILLED TO + ORDER DETAILS
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: _box(
                  title: 'Billed to',
                  children: [
                    pw.Text(
                      customer,
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: _text,
                      ),
                    ),
                    if (phone.isNotEmpty) ...[
                      pw.SizedBox(height: 3),
                      pw.Text(
                        phone,
                        style: pw.TextStyle(fontSize: 9.5, color: _text),
                      ),
                    ],
                    ...addressLines.map(
                          (line) => pw.Padding(
                        padding: const pw.EdgeInsets.only(top: 3),
                        child: pw.Text(
                          line,
                          style: pw.TextStyle(fontSize: 9.5, color: _text),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 14),
              pw.Expanded(
                child: _box(
                  title: 'Order details',
                  children: [
                    _pair('Order ID', orderId),
                    if (placed != null)
                      _pair('Order date', _formatDateTime(placed)),
                    _pair('Order status', status),
                    _pair('Payment', method),
                    _pair('Payment status', payment),
                    if (paidOn != null) _pair('Paid on', _formatDate(paidOn)),
                  ],
                ),
              ),
            ],
          ),

          pw.SizedBox(height: 20),

          // ITEMS
          pw.Text(
            'Items',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: _deepGreen,
            ),
          ),
          pw.SizedBox(height: 8),
          _itemsTable(lines, money),

          pw.SizedBox(height: 14),

          // TOTALS
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.SizedBox(
              width: 250,
              child: pw.Column(
                children: [
                  _totalRow('Subtotal', money(subtotal)),
                  if (showDelivery)
                    _totalRow(
                      'Delivery charges',
                      delivery == 0 ? 'FREE' : money(delivery),
                    ),
                  if (discount > 0)
                    _totalRow('Discount', '- ${money(discount)}'),
                  pw.SizedBox(height: 8),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: pw.BoxDecoration(
                      color: _green,
                      borderRadius: pw.BorderRadius.circular(8),
                    ),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          'TOTAL',
                          style: pw.TextStyle(
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.white,
                          ),
                        ),
                        pw.Text(
                          money(total),
                          style: pw.TextStyle(
                            fontSize: 14,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          pw.SizedBox(height: 22),

          pw.Text(
            payment.toLowerCase() == 'paid'
                ? 'Payment received. Thank you!'
                : 'Payment: $method ($payment). Please keep the exact amount '
                'ready at delivery.',
            style: pw.TextStyle(fontSize: 9.5, color: _grey),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Thank you for shopping with ${StoreInfo.name}. '
                'This is a computer-generated invoice.',
            style: pw.TextStyle(fontSize: 9.5, color: _grey),
          ),
        ],
      ),
    );

    return document.save();
  }

  // ============================================================
  // PDF PIECES
  // ============================================================

  static pw.Widget _box({
    required String title,
    required List<pw.Widget> children,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: _light,
        borderRadius: pw.BorderRadius.circular(10),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title.toUpperCase(),
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: _green,
              letterSpacing: 0.8,
            ),
          ),
          pw.SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }

  static pw.Widget _pair(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 78,
            child: pw.Text(
              label,
              style: pw.TextStyle(fontSize: 9, color: _grey),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: _text,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _totalRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: 10, color: _grey)),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: _text,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _cell(
      String text, {
        pw.TextAlign align = pw.TextAlign.left,
        bool bold = false,
        PdfColor? color,
      }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 10,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: color ?? _text,
        ),
      ),
    );
  }

  static pw.Widget _itemsTable(
      List<_Line> lines,
      String Function(double) money,
      ) {
    final List<pw.TableRow> rows = [
      pw.TableRow(
        repeat: true,
        decoration: pw.BoxDecoration(color: _deepGreen),
        children: [
          _cell('#', bold: true, color: PdfColors.white),
          _cell('Product', bold: true, color: PdfColors.white),
          _cell(
            'Price',
            align: pw.TextAlign.right,
            bold: true,
            color: PdfColors.white,
          ),
          _cell(
            'Qty',
            align: pw.TextAlign.center,
            bold: true,
            color: PdfColors.white,
          ),
          _cell(
            'Amount',
            align: pw.TextAlign.right,
            bold: true,
            color: PdfColors.white,
          ),
        ],
      ),
    ];

    if (lines.isEmpty) {
      rows.add(
        pw.TableRow(
          children: [
            _cell(''),
            _cell('No items found for this order'),
            _cell(''),
            _cell(''),
            _cell(''),
          ],
        ),
      );
    }

    for (int i = 0; i < lines.length; i++) {
      final _Line line = lines[i];

      rows.add(
        pw.TableRow(
          decoration: pw.BoxDecoration(
            color: i.isOdd ? _light : PdfColors.white,
          ),
          children: [
            _cell('${i + 1}'),
            _cell(line.name),
            _cell(money(line.price), align: pw.TextAlign.right),
            _cell('${line.quantity}', align: pw.TextAlign.center),
            _cell(money(line.total), align: pw.TextAlign.right, bold: true),
          ],
        ),
      );
    }

    return pw.Table(
      columnWidths: const {
        0: pw.FixedColumnWidth(28),
        1: pw.FlexColumnWidth(5),
        2: pw.FlexColumnWidth(1.7),
        3: pw.FixedColumnWidth(36),
        4: pw.FlexColumnWidth(1.9),
      },
      border: pw.TableBorder(
        bottom: pw.BorderSide(color: _rule, width: 0.6),
      ),
      children: rows,
    );
  }

  // ============================================================
  // FONTS
  // ============================================================

  /// Poppins (the app's font) has the rupee sign. It is downloaded the first
  /// time. If that fails (no internet), the invoice still works with "Rs.".
  static Future<_Fonts> _loadFonts() async {
    try {
      final pw.Font regular = await PdfGoogleFonts.poppinsRegular();
      final pw.Font bold = await PdfGoogleFonts.poppinsBold();

      return _Fonts(regular: regular, bold: bold);
    } catch (_) {
      return const _Fonts();
    }
  }

  // ============================================================
  // DATA HELPERS
  // ============================================================

  static Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  static String _str(dynamic value, [String fallback = '']) {
    final String text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  static double _num(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  static List<_Line> _lines(dynamic value) {
    if (value is! List) return <_Line>[];

    return value.whereType<Map>().map((raw) {
      final Map<String, dynamic> item = Map<String, dynamic>.from(raw);

      final double price = _num(item['price']);
      final int quantity = _num(item['quantity']).toInt();
      final double total = item['totalPrice'] != null
          ? _num(item['totalPrice'])
          : price * quantity;

      return _Line(_str(item['productName'], 'Product'), price, quantity, total);
    }).toList();
  }

  static DateTime? _date(dynamic value) =>
      value is Timestamp ? value.toDate() : null;

  static String _amount(double value) {
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toStringAsFixed(2);
  }

  static String _two(int value) => value.toString().padLeft(2, '0');

  static String _formatDate(DateTime date) {
    const List<String> months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  static String _formatDateTime(DateTime date) {
    final int hour = date.hour > 12
        ? date.hour - 12
        : date.hour == 0
        ? 12
        : date.hour;
    final String period = date.hour >= 12 ? 'PM' : 'AM';

    return '${_formatDate(date)}, $hour:${_two(date.minute)} $period';
  }
}