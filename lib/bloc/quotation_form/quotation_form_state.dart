import 'package:equatable/equatable.dart';
import '../../models/car_quotation.dart';

enum QuotationFormStatus {
  editing,
  saving,
  saved,
  failure,
}

class QuotationFormState extends Equatable {
  const QuotationFormState({
    this.editingId,
    this.carModel = '',
    this.color = '',
    this.exShowroom = 0,
    this.insurance = 0,
    this.rto = 0,
    this.mTax = 0,
    this.accessories = 0,
    this.sot = 0,
    this.extendedWarranty = 0,
    this.tcsPercentage = 0,
    this.discount = 0,
    this.status = QuotationFormStatus.editing,
    this.savedQuotation,
    this.errorMessage,
    this.prefillVersion = 0,
  });

  final int? editingId;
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
  final QuotationFormStatus status;
  final CarQuotation? savedQuotation;
  final String? errorMessage;
  final int prefillVersion;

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

  CarQuotation toQuotation({DateTime? createdAt}) {
    return CarQuotation(
      id: editingId,
      carModel: carModel.trim(),
      color: color.trim().isEmpty ? 'Standard' : color.trim(),
      exShowroom: exShowroom,
      insurance: insurance,
      rto: rto,
      mTax: mTax,
      accessories: accessories,
      sot: sot,
      extendedWarranty: extendedWarranty,
      tcsPercentage: tcsPercentage,
      discount: discount,
      createdAt: createdAt ?? DateTime.now(),
    );
  }

  QuotationFormState copyWith({
    int? editingId,
    bool clearEditingId = false,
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
    QuotationFormStatus? status,
    CarQuotation? savedQuotation,
    bool clearSavedQuotation = false,
    String? errorMessage,
    bool clearErrorMessage = false,
    int? prefillVersion,
  }) {
    return QuotationFormState(
      editingId: clearEditingId ? null : (editingId ?? this.editingId),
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
      status: status ?? this.status,
      savedQuotation: clearSavedQuotation
          ? null
          : (savedQuotation ?? this.savedQuotation),
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      prefillVersion: prefillVersion ?? this.prefillVersion,
    );
  }

  @override
  List<Object?> get props => [
        editingId,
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
        status,
        savedQuotation,
        errorMessage,
        prefillVersion,
      ];
}
