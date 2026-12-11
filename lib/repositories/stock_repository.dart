import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/stock_item.dart';
import '../services/database_helper.dart';

class StockRepository {
  StockRepository({
    DatabaseHelper? databaseHelper,
    bool? usePrefsStorage,
  })  : _dbHelper = databaseHelper ?? DatabaseHelper.instance,
        _usePrefsStorage = usePrefsStorage ?? kIsWeb;

  static const String _lastUpdatedKey = 'stock_last_updated_iso';
  static const String _sourceLabelKey = 'stock_source_label';
  static const String _prefsStockItemsKey = 'web_stock_items_json';

  final DatabaseHelper _dbHelper;
  final bool _usePrefsStorage;

  Future<void> replaceStock(
    List<StockItem> items,
    DateTime updatedAt, {
    String sourceLabel = 'Excel scanned',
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
