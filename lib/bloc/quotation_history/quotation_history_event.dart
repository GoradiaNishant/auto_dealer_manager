import 'package:equatable/equatable.dart';

abstract class QuotationHistoryEvent extends Equatable {
  const QuotationHistoryEvent();

  @override
  List<Object?> get props => [];
}

class LoadQuotationHistoryEvent extends QuotationHistoryEvent {
  const LoadQuotationHistoryEvent();
}

class DeleteQuotationHistoryEvent extends QuotationHistoryEvent {
  const DeleteQuotationHistoryEvent(this.id);

  final int id;

  @override
  List<Object?> get props => [id];
}
