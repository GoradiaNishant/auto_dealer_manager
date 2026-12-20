import 'package:equatable/equatable.dart';

abstract class PriceListEvent extends Equatable {
  const PriceListEvent();

  @override
  List<Object?> get props => [];
}

class LoadPriceListFromDbEvent extends PriceListEvent {
  const LoadPriceListFromDbEvent();
}

class UploadPriceListFilesEvent extends PriceListEvent {
  const UploadPriceListFilesEvent();
}

class ClearPriceListEvent extends PriceListEvent {
  const ClearPriceListEvent();
}

class ClearPriceListBannerEvent extends PriceListEvent {
  const ClearPriceListBannerEvent();
}

class SyncPriceListWithFirebaseEvent extends PriceListEvent {
  const SyncPriceListWithFirebaseEvent();
}

class PushPriceListToFirebaseEvent extends PriceListEvent {
  const PushPriceListToFirebaseEvent();
}
