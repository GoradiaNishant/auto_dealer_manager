import 'package:flutter/material.dart';
import '../models/car_quotation.dart';
import '../services/pdf_generator_service.dart';

class QuotationPreviewTable extends StatelessWidget {
  const QuotationPreviewTable({
    super.key,
    required this.carModel,
    this.variant = '',
    required this.color,
    required this.exShowroom,
    required this.insurance,
    required this.rto,
    required this.mTax,
    required this.accessories,
    required this.sot,
    required this.extendedWarranty,
    this.fastag = 0,
    required this.tcsPercentage,
    required this.tcsAmount,
    this.extraRows = const [],
    required this.onRoadPrice,
    required this.discount,
    required this.finalPrice,
    this.repaintBoundaryKey,
  });

  final String carModel;
  final String variant;
  final String color;
  final double exShowroom;
  final double insurance;
  final double rto;
  final double mTax;
  final double accessories;
  final double sot;
  final double extendedWarranty;
  final double fastag;
  final double tcsPercentage;
  final double tcsAmount;
  final List<QuotationExtraRow> extraRows;
  final double onRoadPrice;
  final double discount;
  final double finalPrice;
  final GlobalKey? repaintBoundaryKey;

  static const Color _yellowHeader = Color(0xFFFFFF00);
  static const Color _amberRow = Color(0xFFFFA500);
  static const Color _yellowGreenRow = Color(0xFF9ACD32);

  @override
  Widget build(BuildContext context) {
    final tableWidget = Container(
      color: Colors.white,
      padding: const EdgeInsets.all(8),
      child: Table(
        border: TableBorder.all(color: Colors.black, width: 1.2),
        columnWidths: const {
          0: FlexColumnWidth(3),
          1: FlexColumnWidth(2),
        },
        children: [
          _buildHeaderKeyValueRow(
            label: 'Model',
            value: carModel.trim().isEmpty ? '-' : carModel.trim(),
            backgroundColor: _yellowHeader,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
          _buildHeaderKeyValueRow(
            label: 'Variant',
            value: variant.trim().isEmpty ? '-' : variant.trim(),
            backgroundColor: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          _buildHeaderKeyValueRow(
            label: 'Color',
            value: color.trim().isEmpty ? 'Standard' : color.trim(),
            backgroundColor: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          _buildItemRow('Ex-Showroom Price', exShowroom),
          _buildItemRow('Insurance', insurance),
          _buildItemRow('RTO Registration', rto),
          _buildItemRow('M-Tax', mTax),
          _buildItemRow('Accessories', accessories),
          _buildItemRow('SOT', sot),
          _buildItemRow('Extended Warranty', extendedWarranty),
          _buildItemRow('Fastag', fastag),
          _buildItemRow(
            'TCS (${tcsPercentage.toStringAsFixed(tcsPercentage % 1 == 0 ? 0 : 2)}%)',
            tcsAmount,
          ),
          ...extraRows
              .where((row) => row.label.trim().isNotEmpty)
              .map(
                (row) => _buildItemRow(
                  row.label.trim(),
                  row.amount,
                  backgroundColor:
                      row.rowColor != null ? Color(row.rowColor!) : null,
                  prefix: row.isSubtraction && row.amount > 0 ? '- ' : '',
                ),
              ),
          _buildHighlightRow(
            label: 'On-Road Price',
            amount: onRoadPrice,
            backgroundColor: _amberRow,
          ),
          _buildHighlightRow(
            label: 'Discount',
            amount: discount,
            backgroundColor: Colors.white,
            prefix: discount > 0 ? '- ' : '',
          ),
          _buildHighlightRow(
            label: 'Final Price',
            amount: finalPrice,
            backgroundColor: _yellowGreenRow,
            fontSize: 15,
          ),
        ],
      ),
    );

    if (repaintBoundaryKey != null) {
      return RepaintBoundary(
        key: repaintBoundaryKey,
        child: tableWidget,
      );
    }

    return tableWidget;
  }

  TableRow _buildHeaderKeyValueRow({
    required String label,
    required String value,
    required Color backgroundColor,
    required double fontSize,
    required FontWeight fontWeight,
  }) {
    return TableRow(
      decoration: BoxDecoration(color: backgroundColor),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              color: Colors.black,
              fontSize: fontSize,
              fontWeight: fontWeight,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: Colors.black,
              fontSize: fontSize,
              fontWeight: fontWeight,
            ),
          ),
        ),
      ],
    );
  }

  TableRow _buildItemRow(
    String label,
    double amount, {
    Color? backgroundColor,
    String prefix = '',
  }) {
    return TableRow(
      decoration: backgroundColor != null
          ? BoxDecoration(color: backgroundColor)
          : null,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.black87,
              fontSize: 13,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Text(
            '$prefix${PdfGeneratorService.formatCurrency(amount)}',
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: Colors.black,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  TableRow _buildHighlightRow({
    required String label,
    required double amount,
    required Color backgroundColor,
    double fontSize = 13.5,
    String prefix = '',
  }) {
    return TableRow(
      decoration: BoxDecoration(color: backgroundColor),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              color: Colors.black,
              fontSize: fontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Text(
            '$prefix${PdfGeneratorService.formatCurrency(amount)}',
            textAlign: TextAlign.right,
            style: TextStyle(
              color: Colors.black,
              fontSize: fontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}
