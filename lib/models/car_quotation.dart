import 'dart:convert';

import 'package:equatable/equatable.dart';

class QuotationExtraRow extends Equatable {
  const QuotationExtraRow({
    required this.label,
    this.amount = 0,
    this.isSubtraction = false,
    this.rowColor,
  });

  final String label;
  final double amount;
  final bool isSubtraction;
  final int? rowColor;

  double get signedAmount => isSubtraction ? -amount : amount;

  QuotationExtraRow copyWith({
    String? label,
    double? amount,
    bool? isSubtraction,
    int? rowColor,
    bool clearRowColor = false,
  }) {
    return QuotationExtraRow(
      label: label ?? this.label,
      amount: amount ?? this.amount,
      isSubtraction: isSubtraction ?? this.isSubtraction,
      rowColor: clearRowColor ? null : (rowColor ?? this.rowColor),
    );
  }

  Map<String, dynamic> toMap() => {
        'label': label,
        'amount': amount,
        'is_subtraction': isSubtraction,
        if (rowColor != null) 'row_color': rowColor,
      };

  factory QuotationExtraRow.fromMap(Map<String, dynamic> map) {
    final rawAmount = map['amount'];
    final parsed = rawAmount is num
        ? rawAmount.toDouble()
        : double.tryParse(rawAmount?.toString() ?? '') ?? 0.0;
    final rawSub = map['is_subtraction'];
    final isSub = rawSub is bool
        ? rawSub
        : (rawSub is num ? rawSub != 0 : rawSub?.toString() == 'true');
    final rawColor = map['row_color'];
    final parsedColor = rawColor is int
        ? rawColor
        : int.tryParse(rawColor?.toString() ?? '');
    return QuotationExtraRow(
      label: (map['label'] ?? '').toString(),
      amount: parsed,
      isSubtraction: isSub,
      rowColor: parsedColor,
    );
  }

  @override
  List<Object?> get props => [label, amount, isSubtraction, rowColor];
}

class CarQuotation extends Equatable {
  const CarQuotation({
    this.id,
    required this.carModel,
    this.variant = '',
    required this.color,
    required this.exShowroom,
    this.insurance = 0,
    this.rto = 0,
    this.mTax = 0,
    this.accessories = 0,
    this.sot = 0,
    this.extendedWarranty = 0,
    this.fastag = 0,
    this.tcsPercentage = 0,
    this.discount = 0,
    this.extraRows = const [],
    required this.createdAt,
  });

  final int? id;
  final String carModel;
  final String variant;
  final String color;

  String get fullModelName => variant.trim().isEmpty
      ? carModel.trim()
      : '${carModel.trim()} - ${variant.trim()}';
  final double exShowroom;
  final double insurance;
  final double rto;
  final double mTax;
  final double accessories;
  final double sot;
  final double extendedWarranty;
  final double fastag;
  final double tcsPercentage;
  final double discount;
  final List<QuotationExtraRow> extraRows;
  final DateTime createdAt;

  double get tcsAmount => exShowroom * (tcsPercentage / 100);

  double get extraRowsTotal =>
      extraRows.fold(0.0, (sum, row) => sum + row.signedAmount);

  double get onRoadPrice => (exShowroom +
          insurance +
          rto +
          mTax +
          accessories +
          sot +
          extendedWarranty +
          fastag +
          tcsAmount +
          extraRowsTotal)
      .clamp(0.0, double.infinity)
      .toDouble();

  double get finalPrice =>
      (onRoadPrice - discount).clamp(0.0, double.infinity).toDouble();

  CarQuotation copyWith({
    int? id,
    bool clearId = false,
    String? carModel,
    String? variant,
    String? color,
    double? exShowroom,
    double? insurance,
    double? rto,
    double? mTax,
    double? accessories,
    double? sot,
    double? extendedWarranty,
    double? fastag,
    double? tcsPercentage,
    double? discount,
    List<QuotationExtraRow>? extraRows,
    DateTime? createdAt,
  }) {
    return CarQuotation(
      id: clearId ? null : (id ?? this.id),
      carModel: carModel ?? this.carModel,
      variant: variant ?? this.variant,
      color: color ?? this.color,
      exShowroom: exShowroom ?? this.exShowroom,
      insurance: insurance ?? this.insurance,
      rto: rto ?? this.rto,
      mTax: mTax ?? this.mTax,
      accessories: accessories ?? this.accessories,
      sot: sot ?? this.sot,
      extendedWarranty: extendedWarranty ?? this.extendedWarranty,
      fastag: fastag ?? this.fastag,
      tcsPercentage: tcsPercentage ?? this.tcsPercentage,
      discount: discount ?? this.discount,
      extraRows: extraRows ?? this.extraRows,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'car_model': carModel,
      'variant': variant,
      'color': color,
      'ex_showroom': exShowroom,
      'insurance': insurance,
      'rto': rto,
      'm_tax': mTax,
      'accessories': accessories,
      'sot': sot,
      'extended_warranty': extendedWarranty,
      'fastag': fastag,
      'tcs_percentage': tcsPercentage,
      'discount': discount,
      'extra_rows_json':
          jsonEncode(extraRows.map((row) => row.toMap()).toList()),
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory CarQuotation.fromMap(Map<String, dynamic> map) {
    return CarQuotation(
      id: map['id'] as int?,
      carModel: (map['car_model'] ?? '').toString(),
      variant: (map['variant'] ?? '').toString(),
      color: (map['color'] ?? '').toString(),
      exShowroom: _toDouble(map['ex_showroom']),
      insurance: _toDouble(map['insurance']),
      rto: _toDouble(map['rto']),
      mTax: _toDouble(map['m_tax']),
      accessories: _toDouble(map['accessories']),
      sot: _toDouble(map['sot']),
      extendedWarranty: _toDouble(map['extended_warranty']),
      fastag: _toDouble(map['fastag']),
      tcsPercentage: _toDouble(map['tcs_percentage']),
      discount: _toDouble(map['discount']),
      extraRows: _decodeExtraRows(map['extra_rows_json']),
      createdAt: DateTime.tryParse((map['created_at'] ?? '').toString()) ??
          DateTime.now(),
    );
  }

  static List<QuotationExtraRow> _decodeExtraRows(dynamic raw) {
    if (raw == null) return const [];
    try {
      final decoded = raw is String ? jsonDecode(raw) : raw;
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((m) => QuotationExtraRow.fromMap(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  @override
  List<Object?> get props => [
        id,
        carModel,
        variant,
        color,
        exShowroom,
        insurance,
        rto,
        mTax,
        accessories,
        sot,
        extendedWarranty,
        fastag,
        tcsPercentage,
        discount,
        extraRows,
        createdAt,
      ];
}
