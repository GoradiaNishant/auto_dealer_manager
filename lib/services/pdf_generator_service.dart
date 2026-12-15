import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/car_quotation.dart';

class PdfGeneratorService {
  static final NumberFormat _currencyFormatter = NumberFormat.currency(
    locale: 'en_IN',
    symbol: 'Rs. ',
    decimalDigits: 0,
  );

  static String formatCurrency(double amount) {
    return _currencyFormatter.format(amount.round());
  }

  Future<Uint8List> generateQuotationPdfBytes(CarQuotation quotation) async {
    final pdf = pw.Document();
    final formattedDate =
        DateFormat('dd MMM yyyy, hh:mm a').format(quotation.createdAt);

    final yellowHeader = PdfColor.fromHex('#FFFF00');
    final amberRow = PdfColor.fromHex('#FFA500');
    final yellowGreenRow = PdfColor.fromHex('#9ACD32');
    final borderColor = PdfColors.black;

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Text(
                'VEHICLE PRICE QUOTATION',
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 6),
              pw.Text(
                'Date: $formattedDate',
                style: const pw.TextStyle(
                  fontSize: 10,
                  color: PdfColors.grey700,
                ),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 20),
              pw.Table(
                border: pw.TableBorder.all(color: borderColor, width: 1.2),
                columnWidths: {
                  0: const pw.FlexColumnWidth(3),
                  1: const pw.FlexColumnWidth(2),
                },
                children: [
                  _buildHeaderKeyValueRow(
                    label: 'Model',
                    value: quotation.carModel.trim().isEmpty
                        ? '-'
                        : quotation.carModel.trim(),
                    backgroundColor: yellowHeader,
                    fontSize: 13,
                    isBold: true,
                  ),
                  _buildHeaderKeyValueRow(
                    label: 'Variant',
                    value: quotation.variant.trim().isEmpty
                        ? '-'
                        : quotation.variant.trim(),
                    backgroundColor: PdfColors.white,
                    fontSize: 11.5,
                    isBold: true,
                  ),
                  _buildHeaderKeyValueRow(
                    label: 'Color',
                    value: quotation.color.trim().isEmpty
                        ? 'Standard'
                        : quotation.color.trim(),
                    backgroundColor: PdfColors.white,
                    fontSize: 11.5,
                    isBold: true,
                  ),
                  _buildLineItemRow(
                    'Ex-Showroom Price',
                    formatCurrency(quotation.exShowroom),
                  ),
                  _buildLineItemRow(
                    'Insurance',
                    formatCurrency(quotation.insurance),
                  ),
                  _buildLineItemRow(
                    'RTO Registration',
                    formatCurrency(quotation.rto),
                  ),
                  _buildLineItemRow(
                    'M-Tax / Municipal Tax',
                    formatCurrency(quotation.mTax),
                  ),
                  _buildLineItemRow(
                    'Accessories',
                    formatCurrency(quotation.accessories),
                  ),
                  _buildLineItemRow(
                    'SOT',
                    formatCurrency(quotation.sot),
                  ),
                  _buildLineItemRow(
                    'Extended Warranty',
                    formatCurrency(quotation.extendedWarranty),
                  ),
                  _buildLineItemRow(
                    'Fastag',
                    formatCurrency(quotation.fastag),
                  ),
                  _buildLineItemRow(
                    'TCS (${quotation.tcsPercentage.toStringAsFixed(quotation.tcsPercentage % 1 == 0 ? 0 : 2)}%)',
                    formatCurrency(quotation.tcsAmount),
                  ),
                  ...quotation.extraRows
                      .where((row) => row.label.trim().isNotEmpty)
                      .map(
                        (row) {
                          final formatted = row.isSubtraction && row.amount > 0
                              ? '- ${formatCurrency(row.amount)}'
                              : formatCurrency(row.amount);
                          final bg = row.rowColor != null
                              ? PdfColor(
                                  ((row.rowColor! >> 16) & 0xFF) / 255.0,
                                  ((row.rowColor! >> 8) & 0xFF) / 255.0,
                                  (row.rowColor! & 0xFF) / 255.0,
                                )
                              : null;
                          return _buildLineItemRow(
                            row.label.trim(),
                            formatted,
                            backgroundColor: bg,
                          );
                        },
                      ),
                  _buildHighlightRow(
                    'On-Road Price',
                    formatCurrency(quotation.onRoadPrice),
                    backgroundColor: amberRow,
                  ),
                  _buildHighlightRow(
                    'Discount',
                    quotation.discount > 0
                        ? '- ${formatCurrency(quotation.discount)}'
                        : formatCurrency(0),
                    backgroundColor: PdfColors.white,
                  ),
                  _buildHighlightRow(
                    'Final Price',
                    formatCurrency(quotation.finalPrice),
                    backgroundColor: yellowGreenRow,
                    fontSize: 13,
                  ),
                ],
              ),
              pw.SizedBox(height: 18),
              pw.Text(
                '* Prices are subject to change as per manufacturer and RTO norms at the time of delivery.',
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: PdfColors.grey700,
                ),
              ),
            ],
          );
        },
      ),
    );

    return Uint8List.fromList(await pdf.save());
  }

  Future<File> generateQuotationPdf(CarQuotation quotation) async {
    final bytes = await generateQuotationPdfBytes(quotation);
    final dir = await getTemporaryDirectory();
    final safeModel = quotation.fullModelName
        .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final fileName =
        'quotation_${safeModel.isEmpty ? 'vehicle' : safeModel}_${DateTime.now().millisecondsSinceEpoch}.pdf';
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(bytes);
    return file;
  }

  pw.TableRow _buildHeaderKeyValueRow({
    required String label,
    required String value,
    required PdfColor backgroundColor,
    required double fontSize,
    required bool isBold,
  }) {
    final style = pw.TextStyle(
      fontSize: fontSize,
      fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
    );
    return pw.TableRow(
      decoration: pw.BoxDecoration(color: backgroundColor),
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: pw.Text(label, style: style),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: pw.Text(
            value,
            textAlign: pw.TextAlign.right,
            style: style,
          ),
        ),
      ],
    );
  }

  pw.TableRow _buildLineItemRow(
    String label,
    String value, {
    PdfColor? backgroundColor,
  }) {
    return pw.TableRow(
      decoration: backgroundColor != null
          ? pw.BoxDecoration(color: backgroundColor)
          : null,
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: pw.Text(label, style: const pw.TextStyle(fontSize: 11)),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: pw.Text(
            value,
            textAlign: pw.TextAlign.right,
            style: const pw.TextStyle(fontSize: 11),
          ),
        ),
      ],
    );
  }

  pw.TableRow _buildHighlightRow(
    String label,
    String value, {
    required PdfColor backgroundColor,
    double fontSize = 11.5,
  }) {
    return pw.TableRow(
      decoration: pw.BoxDecoration(color: backgroundColor),
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: fontSize,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: pw.Text(
            value,
            textAlign: pw.TextAlign.right,
            style: pw.TextStyle(
              fontSize: fontSize,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}
