import 'package:equatable/equatable.dart';
import '../../models/stock_hierarchy.dart';

abstract class StockState extends Equatable {
  const StockState();

  @override
  List<Object?> get props => [];
}

class StockInitial extends StockState {
  const StockInitial();
}

class StockLoading extends StockState {
  const StockLoading([this.message]);

  final String? message;

  @override
  List<Object?> get props => [message];
}

class StockLoaded extends StockState {
  const StockLoaded({
    required this.models,
    required this.lastUpdated,
    required this.totalUnits,
    this.totalModels = 0,
    this.totalVariants = 0,
    this.allTotalUnits = 0,
    this.allTotalModels = 0,
    this.allTotalVariants = 0,
    this.statusCounts = const {},
    this.availableStatuses = const [],
    this.availableLocations = const [],
    this.sourceLabel = 'Excel scanned',
    this.searchQuery = '',
    this.selectedStatus,
    this.selectedLocation,
    this.isFirebaseSynced = false,
    this.isSyncingToFirebase = false,
    this.firebaseSyncError,
  });

  final List<ModelGroup> models;
  final DateTime? lastUpdated;
  final int totalUnits;
  final int totalModels;
  final int totalVariants;
  final int allTotalUnits;
  final int allTotalModels;
  final int allTotalVariants;
  final Map<String, int> statusCounts;
  final List<String> availableStatuses;
  final List<String> availableLocations;
  final String sourceLabel;
  final String searchQuery;
  final String? selectedStatus;
  final String? selectedLocation;
  final bool isFirebaseSynced;
  final bool isSyncingToFirebase;
  final String? firebaseSyncError;

  bool get hasActiveFilters =>
      searchQuery.isNotEmpty ||
      (selectedStatus != null && selectedStatus!.isNotEmpty) ||
      (selectedLocation != null && selectedLocation!.isNotEmpty);

  @override
  List<Object?> get props => [
        models,
        lastUpdated,
        totalUnits,
        totalModels,
        totalVariants,
        allTotalUnits,
        allTotalModels,
        allTotalVariants,
        statusCounts,
        availableStatuses,
        availableLocations,
        sourceLabel,
        searchQuery,
        selectedStatus,
        selectedLocation,
        isFirebaseSynced,
        isSyncingToFirebase,
        firebaseSyncError,
      ];
}

class StockError extends StockState {
  const StockError(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
