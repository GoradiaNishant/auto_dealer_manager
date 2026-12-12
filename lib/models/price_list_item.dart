import 'package:equatable/equatable.dart';

class PriceListItem extends Equatable {
  const PriceListItem({
    this.id,
    this.sourceFile = '',
    this.effectiveDate = '',
    required this.model,
    required this.variant,
    this.fuelType = '',
    this.transmission = '',
    required this.exShowroom,
    this.insurance = 0,
    this.rto = 0,
    this.mTax = 0,
    this.basicKit = 0,
    this.sot = 0,
    this.ew = 0,
    this.fastag = 0,
    this.tcsAmount = 0,
    this.tcsPercentage = 0,
    this.onRoadPrice = 0,
    this.updatedAt = '',
  });

  final int? id;
  final String sourceFile;
  final String effectiveDate;
  final String model;
  final String variant;
  final String fuelType;
  final String transmission;
  final double exShowroom;
  final double insurance;
  final double rto;
  final double mTax;
  final double basicKit;
  final double sot;
  final double ew;
  final double fastag;
  final double tcsAmount;
  final double tcsPercentage;
  final double onRoadPrice;
  final String updatedAt;

  String get displayName => '$model - $variant';

  PriceListItem copyWith({
    int? id,
    bool clearId = false,
    String? sourceFile,
    String? effectiveDate,
    String? model,
    String? variant,
    String? fuelType,
    String? transmission,
    double? exShowroom,
    double? insurance,
    double? rto,
    double? mTax,
    double? basicKit,
    double? sot,
    double? ew,
    double? fastag,
    double? tcsAmount,
    double? tcsPercentage,
    double? onRoadPrice,
    String? updatedAt,
  }) {
    return PriceListItem(
      id: clearId ? null : (id ?? this.id),
      sourceFile: sourceFile ?? this.sourceFile,
      effectiveDate: effectiveDate ?? this.effectiveDate,
      model: model ?? this.model,
      variant: variant ?? this.variant,
      fuelType: fuelType ?? this.fuelType,
      transmission: transmission ?? this.transmission,
      exShowroom: exShowroom ?? this.exShowroom,
      insurance: insurance ?? this.insurance,
      rto: rto ?? this.rto,
      mTax: mTax ?? this.mTax,
      basicKit: basicKit ?? this.basicKit,
      sot: sot ?? this.sot,
      ew: ew ?? this.ew,
      fastag: fastag ?? this.fastag,
      tcsAmount: tcsAmount ?? this.tcsAmount,
      tcsPercentage: tcsPercentage ?? this.tcsPercentage,
      onRoadPrice: onRoadPrice ?? this.onRoadPrice,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'source_file': sourceFile,
      'effective_date': effectiveDate,
      'model': model,
      'variant': variant,
      'fuel_type': fuelType,
      'transmission': transmission,
      'ex_showroom': exShowroom,
      'insurance': insurance,
      'rto': rto,
      'm_tax': mTax,
      'basic_kit': basicKit,
      'sot': sot,
      'ew': ew,
      'fastag': fastag,
      'tcs_amount': tcsAmount,
      'tcs_percentage': tcsPercentage,
      'on_road_price': onRoadPrice,
      'updated_at': updatedAt,
    };
  }

  factory PriceListItem.fromMap(Map<String, dynamic> map) {
    return PriceListItem(
      id: map['id'] as int?,
      sourceFile: (map['source_file'] ?? '').toString(),
      effectiveDate: (map['effective_date'] ?? '').toString(),
      model: (map['model'] ?? '').toString(),
      variant: (map['variant'] ?? '').toString(),
      fuelType: (map['fuel_type'] ?? '').toString(),
      transmission: (map['transmission'] ?? '').toString(),
      exShowroom: _toDouble(map['ex_showroom']),
      insurance: _toDouble(map['insurance']),
      rto: _toDouble(map['rto']),
      mTax: _toDouble(map['m_tax']),
      basicKit: _toDouble(map['basic_kit']),
      sot: _toDouble(map['sot']),
      ew: _toDouble(map['ew']),
      fastag: _toDouble(map['fastag']),
      tcsAmount: _toDouble(map['tcs_amount']),
      tcsPercentage: _toDouble(map['tcs_percentage']),
      onRoadPrice: _toDouble(map['on_road_price']),
      updatedAt: (map['updated_at'] ?? '').toString(),
    );
  }

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  @override
  List<Object?> get props => [
        id,
        sourceFile,
        effectiveDate,
        model,
        variant,
        fuelType,
        transmission,
        exShowroom,
        insurance,
        rto,
        mTax,
        basicKit,
        sot,
        ew,
        fastag,
        tcsAmount,
        tcsPercentage,
        onRoadPrice,
        updatedAt,
      ];
}
