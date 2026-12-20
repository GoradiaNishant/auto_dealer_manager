import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../models/stock_hierarchy.dart';
import '../../models/stock_item.dart';
import '../../repositories/stock_repository.dart';
import '../../services/stock_excel_scanner_service.dart';
import '../../services/stock_pdf_parser_service.dart';
import 'stock_event.dart';
import 'stock_state.dart';

class StockBloc extends Bloc<StockEvent, StockState> {
  StockBloc({
    required this._stockRepository,
    StockExcelScannerService? excelScannerService,
    StockPdfParserService? pdfParserService,
  })  : _scannerService = excelScannerService ??
            StockExcelScannerService(pdfParserService: pdfParserService),
        super(const StockInitial()) {
    on<LoadStockFromDbEvent>(_onLoadFromDb);
    on<SyncStockWithFirebaseEvent>(_onSyncWithFirebase);
    on<PushStockToFirebaseEvent>(_onPushToFirebase);
    on<UploadStockFileEvent>(_onUploadFile);
    on<SearchStockEvent>(_onSearchStock);
    on<FilterStockByStatusEvent>(_onFilterByStatus);
    on<FilterStockByLocationEvent>(_onFilterByLocation);
    on<ClearStockFiltersEvent>(_onClearFilters);
    on<ClearStockEvent>(_onClearStock);
  }

  final StockRepository _stockRepository;
  final StockExcelScannerService _scannerService;

  List<StockItem> _allItems = const [];
  List<String> _availableStatuses = const [];
  List<String> _availableLocations = const [];
  int _allTotalModels = 0;
  int _allTotalVariants = 0;
  DateTime? _lastUpdated;
  String _sourceLabel = 'Excel scanned';
  String _currentQuery = '';
  String? _selectedStatus;
  String? _selectedLocation;
  bool _isUploading = false;
  bool _isFirebaseSynced = false;
  bool _isSyncingToFirebase = false;
  String? _firebaseSyncError;
  int _buildSeq = 0;
  StreamSubscription<String?>? _firebaseWatchSub;
  String? _lastSeenRemoteRevision;

  @override
  Future<void> close() async {
    await _firebaseWatchSub?.cancel();
    return super.close();
  }

  Future<void> _onLoadFromDb(
    LoadStockFromDbEvent event,
    Emitter<StockState> emit,
  ) async {
    emit(const StockLoading('Loading saved stock inventory...'));
    try {
      final items = await _stockRepository.getAllStock();
      final lastUpdated = await _stockRepository.getLastUpdated();
      final sourceLabel = await _stockRepository.getSourceLabel();
      await _setFullDataset(
        items,
        lastUpdated: lastUpdated,
        sourceLabel: sourceLabel ?? 'Excel scanned',
      );
      emit(await _buildLoadedStateAsync());

      if (_stockRepository.isFirebaseEnabled) {
        add(const SyncStockWithFirebaseEvent());
      }
    } catch (error) {
      emit(StockError('Failed to load stock from database: $error'));
    }
  }

  void _ensureFirebaseWatch() {
    if (_firebaseWatchSub != null || !_stockRepository.isFirebaseEnabled) {
      return;
    }
    _firebaseWatchSub = _stockRepository.watchFirebaseRevisions().listen(
      (revision) {
        if (revision == null) return;
        if (_lastSeenRemoteRevision == null) {
          _lastSeenRemoteRevision = revision;
          return;
        }
        if (revision != _lastSeenRemoteRevision && !_isUploading) {
          _lastSeenRemoteRevision = revision;
          add(const SyncStockWithFirebaseEvent());
        }
      },
      onError: (Object _, StackTrace _) {},
    );
  }

  Future<void> _onSyncWithFirebase(
    SyncStockWithFirebaseEvent event,
    Emitter<StockState> emit,
  ) async {
    if (!_stockRepository.isFirebaseEnabled) return;
    final sync = await _stockRepository.syncStockFromFirebase();
    _isFirebaseSynced = sync.syncedFromCloud;
    _firebaseSyncError = sync.syncError;
    if (sync.syncedFromCloud) {
      await _setFullDataset(
        sync.items,
        lastUpdated: sync.lastUpdated,
        sourceLabel: sync.sourceLabel,
      );
    }
    emit(await _buildLoadedStateAsync());
    _ensureFirebaseWatch();
  }

  Future<void> _onUploadFile(
    UploadStockFileEvent event,
    Emitter<StockState> emit,
  ) async {
    if (_isUploading) return;
    _isUploading = true;

    emit(const StockLoading('Scanning Excel workbook...'));
    try {
      final outcome = await _scannerService.pickAndScanStockFile();
      if (outcome == null) {
        emit(await _buildLoadedStateAsync());
        return;
      }

      final now = DateTime.now();
      if (_stockRepository.isFirebaseEnabled) {
        await _stockRepository.saveStockLocally(
          outcome.items,
          now,
          sourceLabel: outcome.sourceLabel,
        );
      } else {
        await _stockRepository.replaceStock(
          outcome.items,
          now,
          sourceLabel: outcome.sourceLabel,
        );
      }
      _isFirebaseSynced = false;
      _firebaseSyncError = null;
      await _setFullDataset(
        outcome.items,
        lastUpdated: now,
        sourceLabel: outcome.sourceLabel,
      );
      // Show scanned stock immediately before syncing to Cloud Firestore.
      _isFirebaseSynced = false;
      _firebaseSyncError = null;
      _isSyncingToFirebase = _stockRepository.isFirebaseEnabled;
      emit(await _buildLoadedStateAsync());

      if (_stockRepository.isFirebaseEnabled) {
        final synced = await _stockRepository.pushStockToFirebase(
          outcome.items,
          now,
          sourceLabel: outcome.sourceLabel,
        );
        _isSyncingToFirebase = false;
        _isFirebaseSynced = synced;
        _firebaseSyncError = _stockRepository.lastSyncError;
        if (_isFirebaseSynced) {
          _lastSeenRemoteRevision =
              '${now.toIso8601String()}_${outcome.items.length}';
        }
        emit(await _buildLoadedStateAsync());
        _ensureFirebaseWatch();
      }
    } on StockExcelScanException catch (error) {
      _isSyncingToFirebase = false;
      emit(StockError(error.message));
    } on StockPdfParseException catch (error) {
      _isSyncingToFirebase = false;
      emit(StockError(error.message));
    } catch (error) {
      _isSyncingToFirebase = false;
      emit(StockError('Unexpected error while scanning stock file: $error'));
    } finally {
      _isUploading = false;
      _isSyncingToFirebase = false;
    }
  }

  Future<void> _onPushToFirebase(
    PushStockToFirebaseEvent event,
    Emitter<StockState> emit,
  ) async {
    if (!_stockRepository.isFirebaseEnabled || _isUploading) return;
    if (_allItems.isEmpty) {
      await _onSyncWithFirebase(const SyncStockWithFirebaseEvent(), emit);
      return;
    }

    _isUploading = true;
    _isSyncingToFirebase = true;
    _firebaseSyncError = null;
    emit(await _buildLoadedStateAsync());
    try {
      final pushTime = _lastUpdated ?? DateTime.now();
      final synced = await _stockRepository.pushStockToFirebase(
        _allItems,
        pushTime,
        sourceLabel: _sourceLabel,
      );
      _isSyncingToFirebase = false;
      _isFirebaseSynced = synced;
      _firebaseSyncError = _stockRepository.lastSyncError;
      if (_isFirebaseSynced) {
        _lastUpdated = pushTime;
        _lastSeenRemoteRevision =
            '${pushTime.toIso8601String()}_${_allItems.length}';
      }
      emit(await _buildLoadedStateAsync());
      _ensureFirebaseWatch();
    } finally {
      _isUploading = false;
      _isSyncingToFirebase = false;
    }
  }

  Future<void> _onSearchStock(
    SearchStockEvent event,
    Emitter<StockState> emit,
  ) async {
    _currentQuery = StockItem.normalizeWhitespace(event.query);
    await _emitFilteredState(emit);
  }

  Future<void> _onFilterByStatus(
    FilterStockByStatusEvent event,
    Emitter<StockState> emit,
  ) async {
    _selectedStatus =
        (event.status == null || event.status!.isEmpty) ? null : event.status;
    await _emitFilteredState(emit);
  }

  Future<void> _onFilterByLocation(
    FilterStockByLocationEvent event,
    Emitter<StockState> emit,
  ) async {
    _selectedLocation = (event.location == null || event.location!.isEmpty)
        ? null
        : event.location;
    await _emitFilteredState(emit);
  }

  Future<void> _onClearFilters(
    ClearStockFiltersEvent event,
    Emitter<StockState> emit,
  ) async {
    _currentQuery = '';
    _selectedStatus = null;
    _selectedLocation = null;
    await _emitFilteredState(emit);
  }

  Future<void> _onClearStock(
    ClearStockEvent event,
    Emitter<StockState> emit,
  ) async {
    _isUploading = true;
    emit(const StockLoading('Clearing stock...'));
    try {
      await _stockRepository.clearStock();
      _isFirebaseSynced = _stockRepository.lastSyncedToCloud;
      _firebaseSyncError = _stockRepository.lastSyncError;
      await _setFullDataset(
        const [],
        lastUpdated: null,
        sourceLabel: 'Excel scanned',
      );
      emit(await _buildLoadedStateAsync());
    } catch (error) {
      emit(StockError('Failed to clear stock: $error'));
    } finally {
      _isUploading = false;
    }
  }

  Future<void> _setFullDataset(
    List<StockItem> items, {
    required DateTime? lastUpdated,
    required String sourceLabel,
  }) async {
    _allItems = items;
    _lastUpdated = lastUpdated;
    _sourceLabel = sourceLabel;
    _currentQuery = '';
    _selectedStatus = null;
    _selectedLocation = null;

    if (items.isEmpty) {
      _availableStatuses = const [];
      _availableLocations = const [];
      _allTotalModels = 0;
      _allTotalVariants = 0;
      return;
    }

    final fullResult = items.length > 150
        ? await compute(StockHierarchy.buildResult, items)
        : StockHierarchy.buildResult(items);

    _allTotalModels = fullResult.totalModels;
    _allTotalVariants = fullResult.totalVariants;
    _availableStatuses = fullResult.statusCounts.keys.toList();

    final locSet = <String>{};
    for (final item in items) {
      if (StockItem.isMeaningfulLocation(item.customerLocation)) {
        locSet.add(item.customerLocation.trim());
      }
      if (StockItem.isMeaningfulLocation(item.stockLocation)) {
        locSet.add(item.stockLocation.trim());
      }
    }
    _availableLocations = locSet.toList()..sort();
  }

  Future<void> _emitFilteredState(Emitter<StockState> emit) async {
    final seq = ++_buildSeq;
    final loaded = await _buildLoadedStateAsync();
    if (seq == _buildSeq && !emit.isDone) {
      emit(loaded);
    }
  }

  Future<StockLoaded> _buildLoadedStateAsync() async {
    final query = _currentQuery;
    final statusFilter = _selectedStatus;
    final locationFilter = _selectedLocation;
    final hasFilters = query.isNotEmpty ||
        statusFilter != null ||
        locationFilter != null;

    final filtered = !hasFilters
        ? _allItems
        : _allItems
            .where(
              (item) => item.matchesFilters(
                searchQuery: query,
                statusFilter: statusFilter,
                locationFilter: locationFilter,
              ),
            )
            .toList();

    final result = filtered.length > 150
        ? await compute(StockHierarchy.buildResult, filtered)
        : StockHierarchy.buildResult(filtered);

    return StockLoaded(
      models: result.models,
      lastUpdated: _lastUpdated,
      totalUnits: result.totalRecords,
      totalModels: result.totalModels,
      totalVariants: result.totalVariants,
      allTotalUnits: _allItems.length,
      allTotalModels: _allTotalModels,
      allTotalVariants: _allTotalVariants,
      statusCounts: result.statusCounts,
      availableStatuses: _availableStatuses,
      availableLocations: _availableLocations,
      sourceLabel: _sourceLabel,
      searchQuery: query,
      selectedStatus: statusFilter,
      selectedLocation: locationFilter,
      isFirebaseSynced: _isFirebaseSynced,
      isSyncingToFirebase: _isSyncingToFirebase,
      firebaseSyncError: _firebaseSyncError,
    );
  }
}
