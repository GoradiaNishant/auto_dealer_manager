import 'package:flutter_bloc/flutter_bloc.dart';
import '../../models/car_quotation.dart';
import '../../repositories/quotation_repository.dart';
import 'quotation_form_event.dart';
import 'quotation_form_state.dart';

class QuotationFormBloc extends Bloc<QuotationFormEvent, QuotationFormState> {
  QuotationFormBloc({
    required this._quotationRepository,
  }) : super(const QuotationFormState()) {
    on<QuotationFormInitRequested>(_onInitRequested);
    on<QuotationCarModelChanged>((event, emit) {
      emit(state.copyWith(
        carModel: event.carModel,
        clearSelectedPriceItem: true,
        status: QuotationFormStatus.editing,
        clearErrorMessage: true,
      ));
    });
    on<QuotationVariantChanged>((event, emit) {
      emit(state.copyWith(
        variant: event.variant,
        clearSelectedPriceItem: true,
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
    on<QuotationFastagChanged>((event, emit) {
      emit(state.copyWith(
        fastag: _parseAmount(event.value),
        status: QuotationFormStatus.editing,
        clearErrorMessage: true,
      ));
    });
    on<QuotationExtraRowAdded>(_onExtraRowAdded);
    on<QuotationExtraRowUpdated>(_onExtraRowUpdated);
    on<QuotationExtraRowRemoved>(_onExtraRowRemoved);
    on<QuotationSaveTableFormatRequested>(_onSaveTableFormat);
    on<QuotationApplyPriceListItemRequested>(_onApplyPriceListItem);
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
      final p = event.priceItem;
      final keptRows =
          state.extraRows.isNotEmpty ? state.extraRows : state.savedFormatRows;
      if (p != null) {
        emit(state.copyWith(
          clearEditingId: true,
          carModel: event.carModel,
          variant: event.variant.trim().isNotEmpty ? event.variant : p.variant,
          color: event.color,
          exShowroom: p.exShowroom,
          insurance: p.insurance,
          rto: p.rto,
          mTax: p.mTax,
          accessories: p.basicKit,
          sot: p.sot,
          extendedWarranty: p.ew,
          fastag: p.fastag,
          tcsPercentage: p.tcsPercentage,
          discount: 0,
          extraRows: keptRows,
          selectedPriceItem: p,
          status: QuotationFormStatus.editing,
          clearSavedQuotation: true,
          clearErrorMessage: true,
          prefillVersion: state.prefillVersion + 1,
        ));
      } else {
        emit(state.copyWith(
          clearEditingId: true,
          carModel: event.carModel,
          variant: event.variant,
          color: event.color,
          extraRows: keptRows,
          clearSelectedPriceItem: true,
          status: QuotationFormStatus.editing,
          clearSavedQuotation: true,
          clearErrorMessage: true,
          prefillVersion: state.prefillVersion + 1,
        ));
      }
    });
    on<QuotationLoadExistingRequested>((event, emit) {
      final q = event.quotation;
      emit(QuotationFormState(
        carModel: q.carModel,
        variant: q.variant,
        color: q.color,
        exShowroom: q.exShowroom,
        insurance: q.insurance,
        rto: q.rto,
        mTax: q.mTax,
        accessories: q.accessories,
        sot: q.sot,
        extendedWarranty: q.extendedWarranty,
        fastag: q.fastag,
        tcsPercentage: q.tcsPercentage,
        discount: q.discount,
        extraRows: q.extraRows,
        savedFormatRows: state.savedFormatRows,
        status: QuotationFormStatus.editing,
        prefillVersion: state.prefillVersion + 1,
      ));
    });
    on<QuotationSubmitRequested>(_onSubmitRequested);
    on<QuotationResetRequested>((event, emit) {
      emit(QuotationFormState(
        extraRows: state.savedFormatRows,
        savedFormatRows: state.savedFormatRows,
        prefillVersion: state.prefillVersion + 1,
      ));
    });
    on<QuotationStatusCleared>((event, emit) {
      emit(state.copyWith(
        status: QuotationFormStatus.editing,
        clearErrorMessage: true,
        clearFormatMessage: true,
      ));
    });
  }

  final QuotationRepository _quotationRepository;

  Future<void> _onInitRequested(
    QuotationFormInitRequested event,
    Emitter<QuotationFormState> emit,
  ) async {
    final formatRows = await _quotationRepository.getSavedTableFormat();
    if (formatRows.isEmpty) return;
    final hasAnyCustom = state.extraRows.isNotEmpty;
    emit(state.copyWith(
      savedFormatRows: formatRows,
      extraRows: hasAnyCustom ? state.extraRows : formatRows,
      prefillVersion:
          hasAnyCustom ? state.prefillVersion : state.prefillVersion + 1,
    ));
  }

  Future<void> _onExtraRowAdded(
    QuotationExtraRowAdded event,
    Emitter<QuotationFormState> emit,
  ) async {
    final label = event.label.trim();
    if (label.isEmpty) return;
    final updatedRows = [
      ...state.extraRows,
      QuotationExtraRow(
        label: label,
        amount: event.amount,
        isSubtraction: event.isSubtraction,
        rowColor: event.rowColor,
      ),
    ];

    var savedFormat = state.savedFormatRows;
    String? msg;
    if (event.saveToFormat) {
      savedFormat = updatedRows
          .where((r) => r.label.trim().isNotEmpty)
          .map((r) => r.copyWith(label: r.label.trim()))
          .toList();
      await _quotationRepository.saveTableFormat(savedFormat);
      msg = 'Added "$label" & saved table format.';
    }

    emit(state.copyWith(
      extraRows: updatedRows,
      savedFormatRows: savedFormat,
      status: QuotationFormStatus.editing,
      clearErrorMessage: true,
      formatMessage: msg,
      prefillVersion: state.prefillVersion + 1,
    ));
  }

  void _onExtraRowUpdated(
    QuotationExtraRowUpdated event,
    Emitter<QuotationFormState> emit,
  ) {
    if (event.index < 0 || event.index >= state.extraRows.length) return;
    final existing = state.extraRows[event.index];
    final updated = List<QuotationExtraRow>.of(state.extraRows);
    updated[event.index] = existing.copyWith(
      label: event.label,
      amount: _parseAmount(event.amountRaw),
      isSubtraction: event.isSubtraction,
      rowColor: event.rowColor,
      clearRowColor: event.clearRowColor,
    );
    emit(state.copyWith(
      extraRows: updated,
      status: QuotationFormStatus.editing,
      clearErrorMessage: true,
    ));
  }

  Future<void> _onExtraRowRemoved(
    QuotationExtraRowRemoved event,
    Emitter<QuotationFormState> emit,
  ) async {
    if (event.index < 0 || event.index >= state.extraRows.length) return;
    final updated = List<QuotationExtraRow>.of(state.extraRows)
      ..removeAt(event.index);
    emit(state.copyWith(
      extraRows: updated,
      status: QuotationFormStatus.editing,
      clearErrorMessage: true,
      prefillVersion: state.prefillVersion + 1,
    ));
  }

  Future<void> _onSaveTableFormat(
    QuotationSaveTableFormatRequested event,
    Emitter<QuotationFormState> emit,
  ) async {
    final sanitized = state.extraRows
        .where((r) => r.label.trim().isNotEmpty)
        .map((r) => r.copyWith(label: r.label.trim()))
        .toList();
    await _quotationRepository.saveTableFormat(sanitized);
    emit(state.copyWith(
      extraRows: sanitized,
      savedFormatRows: sanitized,
      formatMessage: sanitized.isEmpty
          ? 'Saved default table format (no extra rows).'
          : 'Saved table format with ${sanitized.length} custom row(s).',
      prefillVersion: state.prefillVersion + 1,
    ));
  }

  void _onApplyPriceListItem(
    QuotationApplyPriceListItemRequested event,
    Emitter<QuotationFormState> emit,
  ) {
    final p = event.priceItem;
    emit(state.copyWith(
      carModel: event.carModelOverride ?? p.model,
      variant: p.variant,
      exShowroom: p.exShowroom,
      insurance: p.insurance,
      rto: p.rto,
      mTax: p.mTax,
      accessories: p.basicKit,
      sot: p.sot,
      extendedWarranty: p.ew,
      fastag: p.fastag,
      tcsPercentage: p.tcsPercentage,
      discount: 0,
      selectedPriceItem: p,
      status: QuotationFormStatus.editing,
      clearSavedQuotation: true,
      clearErrorMessage: true,
      prefillVersion: state.prefillVersion + 1,
    ));
  }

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
