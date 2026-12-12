import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/price_list_item.dart';
import '../services/database_helper.dart';

class PriceListRepository {
  PriceListRepository({
    DatabaseHelper? databaseHelper,
    bool? usePrefsStorage,
  })  : _dbHelper = databaseHelper ?? DatabaseHelper.instance,
        _usePrefsStorage = usePrefsStorage ?? kIsWeb;

  static const String _prefsItemsKey = 'web_price_list_items_json';
  static const String _prefsUpdatedAtKey = 'price_list_last_updated_iso';

  final DatabaseHelper _dbHelper;
  final bool _usePrefsStorage;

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
        final sameModel = incomingModels.contains(item.model.trim().toLowerCase());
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
  }
}
