import 'dart:async';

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
    on<SyncPriceListWithFirebaseEvent>(_onSyncWithFirebase);
    on<PushPriceListToFirebaseEvent>(_onPushToFirebase);
    on<UploadPriceListFilesEvent>(_onUploadFiles);
    on<ClearPriceListEvent>(_onClearPriceList);
    on<ClearPriceListBannerEvent>(_onClearBanner);
  }

  final PriceListRepository _repository;
  final PriceListExcelParserService _parserService;
  StreamSubscription<String?>? _firebaseWatchSub;
  String? _lastSeenRemoteRevision;

  @override
  Future<void> close() async {
    await _firebaseWatchSub?.cancel();
    return super.close();
  }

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

      if (_repository.isFirebaseEnabled) {
        add(const SyncPriceListWithFirebaseEvent());
      }
    } catch (error) {
      emit(state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load price list: $error',
      ));
    }
  }

  void _ensureFirebaseWatch() {
    if (_firebaseWatchSub != null || !_repository.isFirebaseEnabled) {
      return;
    }
    _firebaseWatchSub = _repository.watchFirebaseRevisions().listen(
      (revision) {
        if (revision == null) return;
        if (_lastSeenRemoteRevision == null) {
          _lastSeenRemoteRevision = revision;
          return;
        }
        if (revision != _lastSeenRemoteRevision && !state.isLoading) {
          _lastSeenRemoteRevision = revision;
          add(const SyncPriceListWithFirebaseEvent());
        }
      },
      onError: (Object _, StackTrace _) {},
    );
  }

  Future<void> _onSyncWithFirebase(
    SyncPriceListWithFirebaseEvent event,
    Emitter<PriceListState> emit,
  ) async {
    if (!_repository.isFirebaseEnabled) return;
    final sync = await _repository.syncPriceListFromFirebase();
    emit(state.copyWith(
      items: sync.syncedFromCloud ? sync.items : state.items,
      lastUpdated: sync.syncedFromCloud ? sync.lastUpdated : state.lastUpdated,
      isFirebaseSynced: sync.syncedFromCloud,
      errorMessage: sync.syncError,
    ));
    _ensureFirebaseWatch();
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
      final allItems = _repository.isFirebaseEnabled
          ? await _repository.upsertPriceListLocally(
              outcome.items,
              updatedAt: now,
            )
          : await _repository.upsertPriceListItems(
              outcome.items,
              updatedAt: now,
            );

      // Update UI immediately with locally parsed price list entries.
      emit(state.copyWith(
        items: allItems,
        lastUpdated: now,
        isLoading: false,
        isFirebaseSynced: false,
        isSyncingToFirebase: _repository.isFirebaseEnabled,
        statusMessage: _repository.isFirebaseEnabled
            ? null
            : 'Imported ${outcome.items.length} variants from ${outcome.fileNames.length} file(s). Total catalog: ${allItems.length}.',
      ));

      if (_repository.isFirebaseEnabled) {
        final synced = await _repository.pushPriceListToFirebase(
          outcome.items,
          totalCatalogCount: allItems.length,
          updatedAt: now,
        );
        if (synced) {
          _lastSeenRemoteRevision =
              '${now.toIso8601String()}_${allItems.length}';
        }
        emit(state.copyWith(
          isFirebaseSynced: synced,
          isSyncingToFirebase: false,
          statusMessage: synced
              ? 'Imported ${outcome.items.length} variants from ${outcome.fileNames.length} file(s) and synced to Firebase.'
              : 'Imported ${outcome.items.length} variants locally.',
          errorMessage: _repository.lastSyncError,
        ));
        _ensureFirebaseWatch();
      }
    } on PriceListExcelScanException catch (error) {
      emit(state.copyWith(
        isLoading: false,
        isSyncingToFirebase: false,
        errorMessage: error.message,
      ));
    } catch (error) {
      emit(state.copyWith(
        isLoading: false,
        isSyncingToFirebase: false,
        errorMessage: 'Failed to import price list Excel: $error',
      ));
    }
  }

  Future<void> _onPushToFirebase(
    PushPriceListToFirebaseEvent event,
    Emitter<PriceListState> emit,
  ) async {
    if (!_repository.isFirebaseEnabled || state.isSyncingToFirebase) return;
    if (state.items.isEmpty) {
      await _onSyncWithFirebase(
        const SyncPriceListWithFirebaseEvent(),
        emit,
      );
      return;
    }

    emit(state.copyWith(
      isSyncingToFirebase: true,
      clearErrorMessage: true,
      clearStatusMessage: true,
    ));
    final pushTime = state.lastUpdated ?? DateTime.now();
    final synced = await _repository.pushPriceListToFirebase(
      state.items,
      totalCatalogCount: state.items.length,
      updatedAt: pushTime,
    );
    if (synced) {
      _lastSeenRemoteRevision =
          '${pushTime.toIso8601String()}_${state.items.length}';
    }
    emit(state.copyWith(
      lastUpdated: synced ? pushTime : state.lastUpdated,
      isFirebaseSynced: synced,
      isSyncingToFirebase: false,
      statusMessage: synced
          ? 'Synced ${state.items.length} price list variant(s) to Firebase.'
          : null,
      errorMessage: _repository.lastSyncError,
    ));
    _ensureFirebaseWatch();
  }

  Future<void> _onClearPriceList(
    ClearPriceListEvent event,
    Emitter<PriceListState> emit,
  ) async {
    await _repository.clearPriceList();
    emit(PriceListState(
      isFirebaseSynced: _repository.lastSyncedToCloud,
      statusMessage: _repository.lastSyncedToCloud
          ? 'Cleared price list locally and in Firebase.'
          : 'Cleared saved price list data.',
      errorMessage: _repository.lastSyncError,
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
