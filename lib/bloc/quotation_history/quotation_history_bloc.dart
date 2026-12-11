import 'package:flutter_bloc/flutter_bloc.dart';
import '../../repositories/quotation_repository.dart';
import 'quotation_history_event.dart';
import 'quotation_history_state.dart';

class QuotationHistoryBloc
    extends Bloc<QuotationHistoryEvent, QuotationHistoryState> {
  QuotationHistoryBloc({
    required this._quotationRepository,
  }) : super(const QuotationHistoryInitial()) {
    on<LoadQuotationHistoryEvent>(_onLoadHistory);
    on<DeleteQuotationHistoryEvent>(_onDeleteQuotation);
  }

  final QuotationRepository _quotationRepository;

  Future<void> _onLoadHistory(
    LoadQuotationHistoryEvent event,
    Emitter<QuotationHistoryState> emit,
  ) async {
    emit(const QuotationHistoryLoading());
    try {
      final quotations = await _quotationRepository.getAllQuotations();
      emit(QuotationHistoryLoaded(quotations));
    } catch (error) {
      emit(QuotationHistoryError('Failed to load quotation history: $error'));
    }
  }

  Future<void> _onDeleteQuotation(
    DeleteQuotationHistoryEvent event,
    Emitter<QuotationHistoryState> emit,
  ) async {
    try {
      await _quotationRepository.deleteQuotation(event.id);
      final quotations = await _quotationRepository.getAllQuotations();
      emit(QuotationHistoryLoaded(quotations));
    } catch (error) {
      emit(QuotationHistoryError('Failed to delete quotation: $error'));
    }
  }
}
