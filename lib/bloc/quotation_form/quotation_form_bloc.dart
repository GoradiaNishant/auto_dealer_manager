import 'package:flutter_bloc/flutter_bloc.dart';
import '../../repositories/quotation_repository.dart';
import 'quotation_form_event.dart';
import 'quotation_form_state.dart';

class QuotationFormBloc extends Bloc<QuotationFormEvent, QuotationFormState> {
  QuotationFormBloc({
    required this._quotationRepository,
  }) : super(const QuotationFormState()) {
    on<QuotationCarModelChanged>((event, emit) {
      emit(state.copyWith(
        carModel: event.carModel,
        status: QuotationFormStatus.editing,
        clearErrorMessage: true,
      ));
    });
    on<QuotationColorChanged>((event, emit) {
      emit(state.copyWith(
        color: event.color,
        status: QuotationFormStatus.editing,
        clearErrorMessage: true,
      ));
    });
    on<QuotationExShowroomChanged>((event, emit) {
      emit(state.copyWith(
        exShowroom: _parseAmount(event.value),
        status: QuotationFormStatus.editing,
        clearErrorMessage: true,
      ));
    });
    on<QuotationInsuranceChanged>((event, emit) {
      emit(state.copyWith(
        insurance: _parseAmount(event.value),
        status: QuotationFormStatus.editing,
        clearErrorMessage: true,
      ));
    });
    on<QuotationRtoChanged>((event, emit) {
      emit(state.copyWith(
        rto: _parseAmount(event.value),
        status: QuotationFormStatus.editing,
        clearErrorMessage: true,
      ));
    });
    on<QuotationMTaxChanged>((event, emit) {
      emit(state.copyWith(
        mTax: _parseAmount(event.value),
        status: QuotationFormStatus.editing,
        clearErrorMessage: true,
      ));
    });
    on<QuotationAccessoriesChanged>((event, emit) {
      emit(state.copyWith(
        accessories: _parseAmount(event.value),
        status: QuotationFormStatus.editing,
        clearErrorMessage: true,
      ));
    });
    on<QuotationSotChanged>((event, emit) {
      emit(state.copyWith(
        sot: _parseAmount(event.value),
        status: QuotationFormStatus.editing,
        clearErrorMessage: true,
      ));
    });
    on<QuotationExtendedWarrantyChanged>((event, emit) {
      emit(state.copyWith(
        extendedWarranty: _parseAmount(event.value),
        status: QuotationFormStatus.editing,
        clearErrorMessage: true,
      ));
    });
    on<QuotationTcsPercentageChanged>((event, emit) {
      emit(state.copyWith(
        tcsPercentage: _parseAmount(event.value),
        status: QuotationFormStatus.editing,
        clearErrorMessage: true,
      ));
    });
    on<QuotationDiscountChanged>((event, emit) {
      emit(state.copyWith(
        discount: _parseAmount(event.value),
        status: QuotationFormStatus.editing,
        clearErrorMessage: true,
      ));
    });
    on<QuotationPrefillRequested>((event, emit) {
      emit(state.copyWith(
        clearEditingId: true,
        carModel: event.carModel,
        color: event.color,
        status: QuotationFormStatus.editing,
        clearSavedQuotation: true,
        clearErrorMessage: true,
        prefillVersion: state.prefillVersion + 1,
      ));
    });
    on<QuotationLoadExistingRequested>((event, emit) {
      final q = event.quotation;
      emit(QuotationFormState(
        carModel: q.carModel,
        color: q.color,
        exShowroom: q.exShowroom,
        insurance: q.insurance,
        rto: q.rto,
        mTax: q.mTax,
        accessories: q.accessories,
        sot: q.sot,
        extendedWarranty: q.extendedWarranty,
        tcsPercentage: q.tcsPercentage,
        discount: q.discount,
        status: QuotationFormStatus.editing,
        prefillVersion: state.prefillVersion + 1,
      ));
    });
    on<QuotationSubmitRequested>(_onSubmitRequested);
    on<QuotationResetRequested>((event, emit) {
      emit(QuotationFormState(prefillVersion: state.prefillVersion + 1));
    });
    on<QuotationStatusCleared>((event, emit) {
      emit(state.copyWith(
        status: QuotationFormStatus.editing,
        clearErrorMessage: true,
      ));
    });
  }

  final QuotationRepository _quotationRepository;

  static double _parseAmount(String raw) {
    final cleaned = raw.replaceAll(',', '').trim();
    if (cleaned.isEmpty) return 0;
    final parsed = double.tryParse(cleaned);
    if (parsed == null || parsed.isNaN || parsed < 0) return 0;
    return parsed;
  }

  Future<void> _onSubmitRequested(
    QuotationSubmitRequested event,
    Emitter<QuotationFormState> emit,
  ) async {
    if (state.carModel.trim().isEmpty) {
      emit(state.copyWith(
        status: QuotationFormStatus.failure,
        errorMessage: 'Please enter a Car Model before saving.',
      ));
      return;
    }

    if (state.exShowroom <= 0) {
      emit(state.copyWith(
        status: QuotationFormStatus.failure,
        errorMessage: 'Please enter a valid Ex-Showroom price greater than 0.',
      ));
      return;
    }

    emit(state.copyWith(
      status: QuotationFormStatus.saving,
      clearErrorMessage: true,
    ));

    try {
      final saved = await _quotationRepository.saveQuotation(
        state.toQuotation(createdAt: DateTime.now()).copyWith(clearId: true),
      );
      emit(state.copyWith(
        clearEditingId: true,
        status: QuotationFormStatus.saved,
        savedQuotation: saved,
        clearErrorMessage: true,
      ));
    } catch (error) {
      emit(state.copyWith(
        status: QuotationFormStatus.failure,
        errorMessage: 'Failed to save quotation: $error',
      ));
    }
  }
}
