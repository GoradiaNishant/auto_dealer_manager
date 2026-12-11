import 'package:equatable/equatable.dart';
import '../../models/car_quotation.dart';

abstract class QuotationHistoryState extends Equatable {
  const QuotationHistoryState();

  @override
  List<Object?> get props => [];
}

class QuotationHistoryInitial extends QuotationHistoryState {
  const QuotationHistoryInitial();
}

class QuotationHistoryLoading extends QuotationHistoryState {
  const QuotationHistoryLoading();
}

class QuotationHistoryLoaded extends QuotationHistoryState {
  const QuotationHistoryLoaded(this.quotations);

  final List<CarQuotation> quotations;

  @override
  List<Object?> get props => [quotations];
}

class QuotationHistoryError extends QuotationHistoryState {
  const QuotationHistoryError(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
