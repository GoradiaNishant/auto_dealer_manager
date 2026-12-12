import 'package:flutter_bloc/flutter_bloc.dart';

import '../../repositories/price_list_repository.dart';
import '../../services/price_list_excel_parser_service.dart';
import 'price_list_event.dart';
import 'price_list_state.dart';

class PriceListBloc extends Bloc<PriceListEvent, PriceListState> {
  PriceListBloc({
    required PriceListRepository priceListRepository,
    PriceListExcelParserService? parserService,
  })  : _repository = priceListRepository,
        _parserService = parserService ?? PriceListExcelParserService(),
        super(const PriceListState()) {
    on<LoadPriceListFromDbEvent>(_onLoadFromDb);
    on<UploadPriceListFilesEvent>(_onUploadFiles);
    on<ClearPriceListEvent>(_onClearPriceList);
    on<ClearPriceListBannerEvent>(_onClearBanner);
  }

  final PriceListRepository _repository;
  final PriceListExcelParserService _parserService;

  Future<void> _onLoadFromDb(
    LoadPriceListFromDbEvent event,
    Emitter<PriceListState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, clearErrorMessage: true));
    try {
      final items = await _repository.getAllPriceListItems();
      final lastUpdated = await _repository.getLastUpdated();
      emit(state.copyWith(
        items: items,
        lastUpdated: lastUpdated,
        isLoading: false,
      ));
    } catch (error) {
      emit(state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load price list: $error',
      ));
    }
  }

  Future<void> _onUploadFiles(
    UploadPriceListFilesEvent event,
    Emitter<PriceListState> emit,
  ) async {
    if (state.isLoading) return;
    emit(state.copyWith(
      isLoading: true,
      clearErrorMessage: true,
      clearStatusMessage: true,
    ));
    try {
      final outcome = await _parserService.pickAndParsePriceListFiles();
      if (outcome == null) {
        emit(state.copyWith(isLoading: false));
        return;
      }

      final now = DateTime.now();
      final allItems = await _repository.upsertPriceListItems(
        outcome.items,
        updatedAt: now,
      );
      emit(state.copyWith(
        items: allItems,
        lastUpdated: now,
        isLoading: false,
        statusMessage:
            'Imported ${outcome.items.length} variants from ${outcome.fileNames.length} file(s). Total catalog: ${allItems.length} variants.',
      ));
    } on PriceListExcelScanException catch (error) {
      emit(state.copyWith(
        isLoading: false,
        errorMessage: error.message,
      ));
    } catch (error) {
      emit(state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to import price list Excel: $error',
      ));
    }
  }

  Future<void> _onClearPriceList(
    ClearPriceListEvent event,
    Emitter<PriceListState> emit,
  ) async {
    await _repository.clearPriceList();
    emit(const PriceListState(
      statusMessage: 'Cleared saved price list data.',
    ));
  }

  void _onClearBanner(
    ClearPriceListBannerEvent event,
    Emitter<PriceListState> emit,
  ) {
    emit(state.copyWith(
      clearStatusMessage: true,
      clearErrorMessage: true,
    ));
  }
}
