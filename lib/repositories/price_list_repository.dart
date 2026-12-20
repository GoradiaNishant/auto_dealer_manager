import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/price_list_item.dart';
import '../services/database_helper.dart';
import '../services/firebase_sync_service.dart';

class PriceListSyncResult {
  const PriceListSyncResult({
    required this.items,
    required this.lastUpdated,
    required this.syncedFromCloud,
    this.syncError,
  });

  final List<PriceListItem> items;
  final DateTime? lastUpdated;
  final bool syncedFromCloud;
  final String? syncError;
}

class PriceListRepository {
  PriceListRepository({
    DatabaseHelper? databaseHelper,
    bool? usePrefsStorage,
    FirebaseSyncService? firebaseSyncService,
  })  : _dbHelper = databaseHelper ?? DatabaseHelper.instance,
        _usePrefsStorage = usePrefsStorage ?? kIsWeb,
        _firebase = firebaseSyncService ?? FirebaseSyncService();

  static const String _prefsItemsKey = 'web_price_list_items_json';
  static const String _prefsUpdatedAtKey = 'price_list_last_updated_iso';

  final DatabaseHelper _dbHelper;
  final bool _usePrefsStorage;
  final FirebaseSyncService _firebase;

  String? lastSyncError;
  bool lastSyncedToCloud = false;

  bool get isFirebaseEnabled => _firebase.isEnabled;

  Future<List<PriceListItem>> upsertPriceListLocally(
    List<PriceListItem> newItems, {
    DateTime? updatedAt,
  }) async {
    if (newItems.isEmpty) {
      return getAllPriceListItems();
    }
    final timestamp = updatedAt ?? DateTime.now();
    return _upsertLocal(newItems, timestamp);
  }

  Future<bool> pushPriceListToFirebase(
    List<PriceListItem> newItems, {
    required int totalCatalogCount,
    DateTime? updatedAt,
  }) async {
    lastSyncError = null;
    lastSyncedToCloud = false;
    if (!_firebase.isEnabled || newItems.isEmpty) return false;
    final timestamp = updatedAt ?? DateTime.now();
    try {
      await _firebase.pushPriceListUpsert(
        newItems: newItems,
        totalCatalogCount: totalCatalogCount,
        updatedAt: timestamp,
      );
      lastSyncedToCloud = true;
      return true;
    } catch (error) {
      lastSyncError = FirebaseSyncService.formatFirebaseError(error);
      return false;
    }
  }

  /// Upserts imported price list rows, replacing existing entries that came from
  /// the same [sourceFile] or share the same primary model names so re-uploading
  /// an updated file replaces stale prices without removing unrelated models.
  Future<List<PriceListItem>> upsertPriceListItems(
    List<PriceListItem> newItems, {
    DateTime? updatedAt,
  }) async {
    if (newItems.isEmpty) {
      return getAllPriceListItems();
    }

    final timestamp = updatedAt ?? DateTime.now();
    final allItems = await upsertPriceListLocally(
      newItems,
      updatedAt: timestamp,
    );
    await pushPriceListToFirebase(
      newItems,
      totalCatalogCount: allItems.length,
      updatedAt: timestamp,
    );
    return allItems;
  }

  Future<List<PriceListItem>> _upsertLocal(
    List<PriceListItem> newItems,
    DateTime timestamp,
  ) async {
    final prefs = await SharedPreferences.getInstance();

    final incomingFiles = newItems
        .map((e) => e.sourceFile.trim())
        .where((s) => s.isNotEmpty)
        .toSet();
    final incomingModels = newItems
        .map((e) => e.model.trim().toLowerCase())
        .where((s) => s.isNotEmpty)
        .toSet();

    if (_usePrefsStorage) {
      final existing = await getAllPriceListItems();
      existing.removeWhere((item) {
        final sameFile = item.sourceFile.trim().isNotEmpty &&
            incomingFiles.contains(item.sourceFile.trim());
        final sameModel =
            incomingModels.contains(item.model.trim().toLowerCase());
        return sameFile || sameModel;
      });
      existing.addAll(newItems.map((e) => e.copyWith(clearId: true)));
      final encoded = jsonEncode(existing.map((e) => e.toMap()).toList());
      await prefs.setString(_prefsItemsKey, encoded);
      await prefs.setString(_prefsUpdatedAtKey, timestamp.toIso8601String());
      return existing;
    }

    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      for (final file in incomingFiles) {
        await txn.delete(
          DatabaseHelper.tablePriceList,
          where: 'source_file = ?',
          whereArgs: [file],
        );
      }
      for (final modelLower in incomingModels) {
        await txn.delete(
          DatabaseHelper.tablePriceList,
          where: 'LOWER(TRIM(model)) = ?',
          whereArgs: [modelLower],
        );
      }
      final batch = txn.batch();
      for (final item in newItems) {
        batch.insert(
          DatabaseHelper.tablePriceList,
          item.copyWith(clearId: true).toMap(),
        );
      }
      await batch.commit(noResult: true);
    });

    await prefs.setString(_prefsUpdatedAtKey, timestamp.toIso8601String());
    return getAllPriceListItems();
  }

  Future<void> _replaceAllLocal(
    List<PriceListItem> items,
    DateTime timestamp,
  ) async {
    final prefs = await SharedPreferences.getInstance();

    if (_usePrefsStorage) {
      final encoded = jsonEncode(
        items.map((e) => e.copyWith(clearId: true).toMap()).toList(),
      );
      await prefs.setString(_prefsItemsKey, encoded);
    } else {
      final db = await _dbHelper.database;
      await db.transaction((txn) async {
        await txn.delete(DatabaseHelper.tablePriceList);
        final batch = txn.batch();
        for (final item in items) {
          batch.insert(
            DatabaseHelper.tablePriceList,
            item.copyWith(clearId: true).toMap(),
          );
        }
        await batch.commit(noResult: true);
      });
    }

    await prefs.setString(_prefsUpdatedAtKey, timestamp.toIso8601String());
  }

  Future<PriceListSyncResult> syncPriceListFromFirebase() async {
    final localItems = await getAllPriceListItems();
    final localUpdated = await getLastUpdated();

    if (!_firebase.isEnabled) {
      return PriceListSyncResult(
        items: localItems,
        lastUpdated: localUpdated,
        syncedFromCloud: false,
      );
    }

    try {
      final remote = await _firebase.fetchPriceList();
      if (remote.hasRemoteData) {
        final effectiveTime = remote.lastUpdated ?? DateTime.now();
        await _replaceAllLocal(remote.items, effectiveTime);
        lastSyncError = null;
        lastSyncedToCloud = true;
        return PriceListSyncResult(
          items: remote.items,
          lastUpdated: effectiveTime,
          syncedFromCloud: true,
        );
      }

      if (localItems.isNotEmpty) {
        final seedTime = localUpdated ?? DateTime.now();
        await _firebase.pushPriceListUpsert(
          newItems: localItems,
          totalCatalogCount: localItems.length,
          updatedAt: seedTime,
        );
        lastSyncError = null;
        lastSyncedToCloud = true;
        return PriceListSyncResult(
          items: localItems,
          lastUpdated: seedTime,
          syncedFromCloud: true,
        );
      }

      return PriceListSyncResult(
        items: localItems,
        lastUpdated: localUpdated,
        syncedFromCloud: true,
      );
    } catch (error) {
      final msg = FirebaseSyncService.formatFirebaseError(error);
      lastSyncError = msg;
      lastSyncedToCloud = false;
      return PriceListSyncResult(
        items: localItems,
        lastUpdated: localUpdated,
        syncedFromCloud: false,
        syncError: msg,
      );
    }
  }

  Stream<String?> watchFirebaseRevisions() => _firebase.watchPriceListRevision();

  Future<List<PriceListItem>> getAllPriceListItems() async {
    if (_usePrefsStorage) {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsItemsKey);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((e) => PriceListItem.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
    }

    final db = await _dbHelper.database;
    final rows = await db.query(
      DatabaseHelper.tablePriceList,
      orderBy: 'model ASC, id ASC',
    );
    return rows.map(PriceListItem.fromMap).toList();
  }

  Future<DateTime?> getLastUpdated() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsUpdatedAtKey);
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  Future<void> clearPriceList() async {
    final prefs = await SharedPreferences.getInstance();
    if (_usePrefsStorage) {
      await prefs.remove(_prefsItemsKey);
    } else {
      final db = await _dbHelper.database;
      await db.delete(DatabaseHelper.tablePriceList);
    }
    await prefs.remove(_prefsUpdatedAtKey);

    lastSyncError = null;
    lastSyncedToCloud = false;
    if (_firebase.isEnabled) {
      try {
        await _firebase.clearPriceList();
        lastSyncedToCloud = true;
      } catch (error) {
        lastSyncError = FirebaseSyncService.formatFirebaseError(error);
      }
    }
  }
}
