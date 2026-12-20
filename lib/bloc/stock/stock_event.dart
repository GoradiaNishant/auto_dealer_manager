import 'package:equatable/equatable.dart';

abstract class StockEvent extends Equatable {
  const StockEvent();

  @override
  List<Object?> get props => [];
}

class LoadStockFromDbEvent extends StockEvent {
  const LoadStockFromDbEvent();
}

class UploadStockFileEvent extends StockEvent {
  const UploadStockFileEvent();
}

typedef UploadStockPdfEvent = UploadStockFileEvent;

class SearchStockEvent extends StockEvent {
  const SearchStockEvent(this.query);

  final String query;

  @override
  List<Object?> get props => [query];
}

class FilterStockByStatusEvent extends StockEvent {
  const FilterStockByStatusEvent(this.status);

  final String? status;

  @override
  List<Object?> get props => [status];
}

class FilterStockByLocationEvent extends StockEvent {
  const FilterStockByLocationEvent(this.location);

  final String? location;

  @override
  List<Object?> get props => [location];
}

class ClearStockFiltersEvent extends StockEvent {
  const ClearStockFiltersEvent();
}

class ClearStockEvent extends StockEvent {
  const ClearStockEvent();
}

class SyncStockWithFirebaseEvent extends StockEvent {
  const SyncStockWithFirebaseEvent();
}

class PushStockToFirebaseEvent extends StockEvent {
  const PushStockToFirebaseEvent();
}
