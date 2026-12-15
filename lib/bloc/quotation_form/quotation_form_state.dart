import 'package:equatable/equatable.dart';
import '../../models/car_quotation.dart';
import '../../models/price_list_item.dart';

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
    this.variant = '',
    this.color = '',
    this.exShowroom = 0,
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
    this.savedFormatRows = const [],
    this.selectedPriceItem,
    this.status = QuotationFormStatus.editing,
    this.savedQuotation,
    this.errorMessage,
    this.formatMessage,
    this.prefillVersion = 0,
  });

  final int? editingId;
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
  final double discount;
  final List<QuotationExtraRow> extraRows;
  final List<QuotationExtraRow> savedFormatRows;
  final PriceListItem? selectedPriceItem;
  final QuotationFormStatus status;
  final CarQuotation? savedQuotation;
  final String? errorMessage;
  final String? formatMessage;
  final int prefillVersion;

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

  bool get isFormatModified {
    final cleaned = extraRows
        .where((r) => r.label.trim().isNotEmpty)
        .map((r) => r.copyWith(label: r.label.trim()))
        .toList();
    if (cleaned.length != savedFormatRows.length) return true;
    for (var i = 0; i < cleaned.length; i++) {
      if (cleaned[i] != savedFormatRows[i]) return true;
    }
    return false;
  }

  CarQuotation toQuotation({DateTime? createdAt}) {
    final cleanedRows = extraRows
        .where((r) => r.label.trim().isNotEmpty)
        .map((r) => r.copyWith(label: r.label.trim()))
        .toList();
    return CarQuotation(
      id: editingId,
      carModel: carModel.trim(),
      variant: variant.trim(),
      color: color.trim().isEmpty ? 'Standard' : color.trim(),
      exShowroom: exShowroom,
      insurance: insurance,
      rto: rto,
      mTax: mTax,
      accessories: accessories,
      sot: sot,
      extendedWarranty: extendedWarranty,
      fastag: fastag,
      tcsPercentage: tcsPercentage,
      discount: discount,
      extraRows: cleanedRows,
      createdAt: createdAt ?? DateTime.now(),
    );
  }

  QuotationFormState copyWith({
    int? editingId,
    bool clearEditingId = false,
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
    List<QuotationExtraRow>? savedFormatRows,
    PriceListItem? selectedPriceItem,
    bool clearSelectedPriceItem = false,
    QuotationFormStatus? status,
    CarQuotation? savedQuotation,
    bool clearSavedQuotation = false,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? formatMessage,
    bool clearFormatMessage = false,
    int? prefillVersion,
  }) {
    return QuotationFormState(
      editingId: clearEditingId ? null : (editingId ?? this.editingId),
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
      savedFormatRows: savedFormatRows ?? this.savedFormatRows,
      selectedPriceItem: clearSelectedPriceItem
          ? null
          : (selectedPriceItem ?? this.selectedPriceItem),
      status: status ?? this.status,
      savedQuotation: clearSavedQuotation
          ? null
          : (savedQuotation ?? this.savedQuotation),
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      formatMessage:
          clearFormatMessage ? null : (formatMessage ?? this.formatMessage),
      prefillVersion: prefillVersion ?? this.prefillVersion,
    );
  }

  @override
  List<Object?> get props => [
        editingId,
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
        savedFormatRows,
        selectedPriceItem,
        status,
        savedQuotation,
        errorMessage,
        formatMessage,
        prefillVersion,
      ];
}
