import 'package:equatable/equatable.dart';

class CarQuotation extends Equatable {
  const CarQuotation({
    this.id,
    required this.carModel,
    required this.color,
    required this.exShowroom,
    this.insurance = 0,
    this.rto = 0,
    this.mTax = 0,
    this.accessories = 0,
    this.sot = 0,
    this.extendedWarranty = 0,
    this.tcsPercentage = 0,
    this.discount = 0,
    required this.createdAt,
  });

  final int? id;
  final String carModel;
  final String color;
  final double exShowroom;
  final double insurance;
  final double rto;
  final double mTax;
  final double accessories;
  final double sot;
  final double extendedWarranty;
  final double tcsPercentage;
  final double discount;
  final DateTime createdAt;

  double get tcsAmount => exShowroom * (tcsPercentage / 100);

  double get onRoadPrice =>
      exShowroom +
      insurance +
      rto +
      mTax +
      accessories +
      sot +
      extendedWarranty +
      tcsAmount;

  double get finalPrice =>
      (onRoadPrice - discount).clamp(0.0, double.infinity).toDouble();

  CarQuotation copyWith({
    int? id,
    bool clearId = false,
    String? carModel,
    String? color,
    double? exShowroom,
    double? insurance,
    double? rto,
    double? mTax,
    double? accessories,
    double? sot,
    double? extendedWarranty,
    double? tcsPercentage,
    double? discount,
    DateTime? createdAt,
  }) {
    return CarQuotation(
      id: clearId ? null : (id ?? this.id),
      carModel: carModel ?? this.carModel,
      color: color ?? this.color,
      exShowroom: exShowroom ?? this.exShowroom,
      insurance: insurance ?? this.insurance,
      rto: rto ?? this.rto,
      mTax: mTax ?? this.mTax,
      accessories: accessories ?? this.accessories,
      sot: sot ?? this.sot,
      extendedWarranty: extendedWarranty ?? this.extendedWarranty,
      tcsPercentage: tcsPercentage ?? this.tcsPercentage,
      discount: discount ?? this.discount,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'car_model': carModel,
      'color': color,
      'ex_showroom': exShowroom,
      'insurance': insurance,
      'rto': rto,
      'm_tax': mTax,
      'accessories': accessories,
      'sot': sot,
      'extended_warranty': extendedWarranty,
      'tcs_percentage': tcsPercentage,
      'discount': discount,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory CarQuotation.fromMap(Map<String, dynamic> map) {
    return CarQuotation(
      id: map['id'] as int?,
      carModel: (map['car_model'] ?? '').toString(),
      color: (map['color'] ?? '').toString(),
      exShowroom: _toDouble(map['ex_showroom']),
      insurance: _toDouble(map['insurance']),
      rto: _toDouble(map['rto']),
      mTax: _toDouble(map['m_tax']),
      accessories: _toDouble(map['accessories']),
      sot: _toDouble(map['sot']),
      extendedWarranty: _toDouble(map['extended_warranty']),
      tcsPercentage: _toDouble(map['tcs_percentage']),
      discount: _toDouble(map['discount']),
      createdAt: DateTime.tryParse((map['created_at'] ?? '').toString()) ??
          DateTime.now(),
    );
  }

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  @override
  List<Object?> get props => [
        id,
        carModel,
        color,
        exShowroom,
        insurance,
        rto,
        mTax,
        accessories,
        sot,
        extendedWarranty,
        tcsPercentage,
        discount,
        createdAt,
      ];
}
