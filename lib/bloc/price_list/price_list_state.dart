import 'package:equatable/equatable.dart';

import '../../models/price_list_item.dart';

class PriceListState extends Equatable {
  const PriceListState({
    this.items = const [],
    this.lastUpdated,
    this.isLoading = false,
    this.statusMessage,
    this.errorMessage,
  });

  final List<PriceListItem> items;
  final DateTime? lastUpdated;
  final bool isLoading;
  final String? statusMessage;
  final String? errorMessage;

  int get totalModels =>
      items.map((e) => e.model.trim().toLowerCase()).toSet().length;

  int get totalVariants => items.length;

  PriceListState copyWith({
    List<PriceListItem>? items,
    DateTime? lastUpdated,
    bool clearLastUpdated = false,
    bool? isLoading,
    String? statusMessage,
    bool clearStatusMessage = false,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return PriceListState(
      items: items ?? this.items,
      lastUpdated: clearLastUpdated ? null : (lastUpdated ?? this.lastUpdated),
      isLoading: isLoading ?? this.isLoading,
      statusMessage:
          clearStatusMessage ? null : (statusMessage ?? this.statusMessage),
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
        items,
        lastUpdated,
        isLoading,
        statusMessage,
        errorMessage,
      ];
}
