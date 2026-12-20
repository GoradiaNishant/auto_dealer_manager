import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/stock_item.dart';
import '../services/database_helper.dart';
import '../services/firebase_sync_service.dart';

class StockSyncResult {
  const StockSyncResult({
    required this.items,
    required this.lastUpdated,
    required this.sourceLabel,
    required this.syncedFromCloud,
    this.syncError,
  });

  final List<StockItem> items;
  final DateTime? lastUpdated;
  final String sourceLabel;
  final bool syncedFromCloud;
  final String? syncError;
}

class StockRepository {
  StockRepository({
    DatabaseHelper? databaseHelper,
    bool? usePrefsStorage,
    FirebaseSyncService? firebaseSyncService,
  })  : _dbHelper = databaseHelper ?? DatabaseHelper.instance,
        _usePrefsStorage = usePrefsStorage ?? kIsWeb,
        _firebase = firebaseSyncService ?? FirebaseSyncService();

  static const String _lastUpdatedKey = 'stock_last_updated_iso';
  static const String _sourceLabelKey = 'stock_source_label';
  static const String _prefsStockItemsKey = 'web_stock_items_json';

  final DatabaseHelper _dbHelper;
  final bool _usePrefsStorage;
  final FirebaseSyncService _firebase;

  String? lastSyncError;
  bool lastSyncedToCloud = false;

  bool get isFirebaseEnabled => _firebase.isEnabled;

  Future<void> saveStockLocally(
    List<StockItem> items,
    DateTime updatedAt, {
    String sourceLabel = 'Excel scanned',
  }) async {
    await _replaceLocalStock(items, updatedAt, sourceLabel: sourceLabel);
  }

  Future<bool> pushStockToFirebase(
    List<StockItem> items,
    DateTime updatedAt, {
    String sourceLabel = 'Excel scanned',
  }) async {
    lastSyncError = null;
    lastSyncedToCloud = false;
    if (!_firebase.isEnabled) return false;
    try {
      await _firebase.pushStock(
        items: items,
        updatedAt: updatedAt,
        sourceLabel: sourceLabel,
      );
      lastSyncedToCloud = true;
      return true;
    } catch (error) {
      lastSyncError = FirebaseSyncService.formatFirebaseError(error);
      return false;
    }
  }

  Future<void> replaceStock(
    List<StockItem> items,
    DateTime updatedAt, {
    String sourceLabel = 'Excel scanned',
  }) async {
    await saveStockLocally(items, updatedAt, sourceLabel: sourceLabel);
    await pushStockToFirebase(items, updatedAt, sourceLabel: sourceLabel);
  }

  Future<void> _replaceLocalStock(
    List<StockItem> items,
    DateTime updatedAt, {
    required String sourceLabel,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    if (_usePrefsStorage) {
      final encoded = jsonEncode(items.map((item) => item.toMap()).toList());
      await prefs.setString(_prefsStockItemsKey, encoded);
    } else {
      final db = await _dbHelper.database;
      await db.transaction((txn) async {
        await txn.delete(DatabaseHelper.tableStockItems);
        final batch = txn.batch();
        for (final item in items) {
          batch.insert(DatabaseHelper.tableStockItems, item.toMap());
        }
        await batch.commit(noResult: true);
      });
    }

    await prefs.setString(_lastUpdatedKey, updatedAt.toIso8601String());
    await prefs.setString(_sourceLabelKey, sourceLabel);
  }

  Future<StockSyncResult> syncStockFromFirebase() async {
    final localItems = await getAllStock();
    final localUpdated = await getLastUpdated();
    final localLabel = (await getSourceLabel()) ?? 'Excel scanned';

    if (!_firebase.isEnabled) {
      return StockSyncResult(
        items: localItems,
        lastUpdated: localUpdated,
        sourceLabel: localLabel,
        syncedFromCloud: false,
      );
    }

    try {
      final remote = await _firebase.fetchStock();
      if (remote.hasRemoteData) {
        final effectiveTime = remote.lastUpdated ?? DateTime.now();
        await _replaceLocalStock(
          remote.items,
          effectiveTime,
          sourceLabel: remote.sourceLabel,
        );
        lastSyncError = null;
        lastSyncedToCloud = true;
        return StockSyncResult(
          items: remote.items,
          lastUpdated: effectiveTime,
          sourceLabel: remote.sourceLabel,
          syncedFromCloud: true,
        );
      }

      // First-time migration: push local cache up if cloud is empty.
      if (localItems.isNotEmpty) {
        final seedTime = localUpdated ?? DateTime.now();
        await _firebase.pushStock(
          items: localItems,
          updatedAt: seedTime,
          sourceLabel: localLabel,
        );
        lastSyncError = null;
        lastSyncedToCloud = true;
        return StockSyncResult(
          items: localItems,
          lastUpdated: seedTime,
          sourceLabel: localLabel,
          syncedFromCloud: true,
        );
      }

      return StockSyncResult(
        items: localItems,
        lastUpdated: localUpdated,
        sourceLabel: localLabel,
        syncedFromCloud: true,
      );
    } catch (error) {
      final msg = FirebaseSyncService.formatFirebaseError(error);
      lastSyncError = msg;
      lastSyncedToCloud = false;
      return StockSyncResult(
        items: localItems,
        lastUpdated: localUpdated,
        sourceLabel: localLabel,
        syncedFromCloud: false,
        syncError: msg,
      );
    }
  }

  Stream<String?> watchFirebaseRevisions() => _firebase.watchStockRevision();

  Future<List<StockItem>> getAllStock() async {
    if (_usePrefsStorage) {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsStockItemsKey);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((e) => StockItem.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
    }

    final db = await _dbHelper.database;
    final rows = await db.query(
      DatabaseHelper.tableStockItems,
      orderBy: 'id ASC',
    );
    return rows.map(StockItem.fromMap).toList();
  }

  Future<DateTime?> getLastUpdated() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_lastUpdatedKey);
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  Future<String?> getSourceLabel() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_sourceLabelKey);
  }

  Future<void> clearStock() async {
    await _clearLocalStock();

    lastSyncError = null;
    lastSyncedToCloud = false;
    if (_firebase.isEnabled) {
      try {
        await _firebase.clearStock();
        lastSyncedToCloud = true;
      } catch (error) {
        lastSyncError = FirebaseSyncService.formatFirebaseError(error);
      }
    }
  }

  Future<void> _clearLocalStock() async {
    final prefs = await SharedPreferences.getInstance();
    if (_usePrefsStorage) {
      await prefs.remove(_prefsStockItemsKey);
    } else {
      final db = await _dbHelper.database;
      await db.delete(DatabaseHelper.tableStockItems);
    }
    await prefs.remove(_lastUpdatedKey);
    await prefs.remove(_sourceLabelKey);
  }
}
