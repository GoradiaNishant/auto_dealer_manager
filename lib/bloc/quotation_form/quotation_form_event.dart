import 'package:equatable/equatable.dart';
import '../../models/car_quotation.dart';
import '../../models/price_list_item.dart';

abstract class QuotationFormEvent extends Equatable {
  const QuotationFormEvent();

  @override
  List<Object?> get props => [];
}

class QuotationFormInitRequested extends QuotationFormEvent {
  const QuotationFormInitRequested();
}

class QuotationCarModelChanged extends QuotationFormEvent {
  const QuotationCarModelChanged(this.carModel);
  final String carModel;

  @override
  List<Object?> get props => [carModel];
}

class QuotationVariantChanged extends QuotationFormEvent {
  const QuotationVariantChanged(this.variant);
  final String variant;

  @override
  List<Object?> get props => [variant];
}

class QuotationColorChanged extends QuotationFormEvent {
  const QuotationColorChanged(this.color);
  final String color;

  @override
  List<Object?> get props => [color];
}

class QuotationExShowroomChanged extends QuotationFormEvent {
  const QuotationExShowroomChanged(this.value);
  final String value;

  @override
  List<Object?> get props => [value];
}

class QuotationInsuranceChanged extends QuotationFormEvent {
  const QuotationInsuranceChanged(this.value);
  final String value;

  @override
  List<Object?> get props => [value];
}

class QuotationRtoChanged extends QuotationFormEvent {
  const QuotationRtoChanged(this.value);
  final String value;

  @override
  List<Object?> get props => [value];
}

class QuotationMTaxChanged extends QuotationFormEvent {
  const QuotationMTaxChanged(this.value);
  final String value;

  @override
  List<Object?> get props => [value];
}

class QuotationAccessoriesChanged extends QuotationFormEvent {
  const QuotationAccessoriesChanged(this.value);
  final String value;

  @override
  List<Object?> get props => [value];
}

class QuotationSotChanged extends QuotationFormEvent {
  const QuotationSotChanged(this.value);
  final String value;

  @override
  List<Object?> get props => [value];
}

class QuotationExtendedWarrantyChanged extends QuotationFormEvent {
  const QuotationExtendedWarrantyChanged(this.value);
  final String value;

  @override
  List<Object?> get props => [value];
}

class QuotationFastagChanged extends QuotationFormEvent {
  const QuotationFastagChanged(this.value);
  final String value;

  @override
  List<Object?> get props => [value];
}

class QuotationExtraRowAdded extends QuotationFormEvent {
  const QuotationExtraRowAdded({
    required this.label,
    this.amount = 0,
    this.isSubtraction = false,
    this.rowColor,
    this.saveToFormat = true,
  });

  final String label;
  final double amount;
  final bool isSubtraction;
  final int? rowColor;
  final bool saveToFormat;

  @override
  List<Object?> get props =>
      [label, amount, isSubtraction, rowColor, saveToFormat];
}

class QuotationExtraRowUpdated extends QuotationFormEvent {
  const QuotationExtraRowUpdated({
    required this.index,
    required this.label,
    required this.amountRaw,
    this.isSubtraction,
    this.rowColor,
    this.clearRowColor = false,
  });

  final int index;
  final String label;
  final String amountRaw;
  final bool? isSubtraction;
  final int? rowColor;
  final bool clearRowColor;

  @override
  List<Object?> get props => [
        index,
        label,
        amountRaw,
        isSubtraction,
        rowColor,
        clearRowColor,
      ];
}

class QuotationExtraRowRemoved extends QuotationFormEvent {
  const QuotationExtraRowRemoved(this.index);

  final int index;

  @override
  List<Object?> get props => [index];
}

class QuotationSaveTableFormatRequested extends QuotationFormEvent {
  const QuotationSaveTableFormatRequested();
}

class QuotationApplyPriceListItemRequested extends QuotationFormEvent {
  const QuotationApplyPriceListItemRequested(
    this.priceItem, {
    this.carModelOverride,
  });

  final PriceListItem priceItem;
  final String? carModelOverride;

  @override
  List<Object?> get props => [priceItem, carModelOverride];
}

class QuotationTcsPercentageChanged extends QuotationFormEvent {
  const QuotationTcsPercentageChanged(this.value);
  final String value;

  @override
  List<Object?> get props => [value];
}

class QuotationDiscountChanged extends QuotationFormEvent {
  const QuotationDiscountChanged(this.value);
  final String value;

  @override
  List<Object?> get props => [value];
}

class QuotationPrefillRequested extends QuotationFormEvent {
  const QuotationPrefillRequested({
    required this.carModel,
    this.variant = '',
    required this.color,
    this.priceItem,
  });

  final String carModel;
  final String variant;
  final String color;
  final PriceListItem? priceItem;

  @override
  List<Object?> get props => [carModel, variant, color, priceItem];
}

class QuotationLoadExistingRequested extends QuotationFormEvent {
  const QuotationLoadExistingRequested(this.quotation);

  final CarQuotation quotation;

  @override
  List<Object?> get props => [quotation];
}

class QuotationSubmitRequested extends QuotationFormEvent {
  const QuotationSubmitRequested();
}

class QuotationResetRequested extends QuotationFormEvent {
  const QuotationResetRequested();
}

class QuotationStatusCleared extends QuotationFormEvent {
  const QuotationStatusCleared();
}
