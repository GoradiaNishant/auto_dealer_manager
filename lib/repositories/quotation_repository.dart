import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/car_quotation.dart';
import '../services/database_helper.dart';

class QuotationRepository {
  QuotationRepository({
    DatabaseHelper? databaseHelper,
    bool? usePrefsStorage,
  })  : _dbHelper = databaseHelper ?? DatabaseHelper.instance,
        _usePrefsStorage = usePrefsStorage ?? kIsWeb;

  static const int maxHistoryCount = 100;
  static const String _prefsQuotationsKey = 'web_quotations_json';
  static const String _prefsNextIdKey = 'web_quotations_next_id';
  static const String _prefsSavedFormatKey = 'quotation_saved_table_format_v1';

  final DatabaseHelper _dbHelper;
  final bool _usePrefsStorage;

  Future<CarQuotation> saveQuotation(CarQuotation quotation) async {
    if (_usePrefsStorage) {
      return _saveQuotationToPrefs(quotation);
    }

    final db = await _dbHelper.database;
    return db.transaction((txn) async {
      final CarQuotation saved;
      if (quotation.id != null) {
        await txn.update(
          DatabaseHelper.tableQuotations,
          quotation.toMap(),
          where: 'id = ?',
          whereArgs: [quotation.id],
        );
        saved = quotation;
      } else {
        final id = await txn.insert(
          DatabaseHelper.tableQuotations,
          quotation.toMap(),
        );
        saved = quotation.copyWith(id: id);
      }

      // Keep only the latest [maxHistoryCount] quotations in history.
      await txn.rawDelete('''
        DELETE FROM ${DatabaseHelper.tableQuotations}
        WHERE id NOT IN (
          SELECT id FROM ${DatabaseHelper.tableQuotations}
          ORDER BY created_at DESC, id DESC
          LIMIT ?
        )
      ''', [maxHistoryCount]);

      return saved;
    });
  }

  Future<List<CarQuotation>> getAllQuotations() async {
    if (_usePrefsStorage) {
      return _getAllQuotationsFromPrefs();
    }

    final db = await _dbHelper.database;
    final rows = await db.query(
      DatabaseHelper.tableQuotations,
      orderBy: 'created_at DESC, id DESC',
      limit: maxHistoryCount,
    );
    return rows.map(CarQuotation.fromMap).toList();
  }

  Future<void> deleteQuotation(int id) async {
    if (_usePrefsStorage) {
      final prefs = await SharedPreferences.getInstance();
      final list = await _getAllQuotationsFromPrefs();
      list.removeWhere((q) => q.id == id);
      await _persistQuotationsToPrefs(prefs, list);
      return;
    }

    final db = await _dbHelper.database;
    await db.delete(
      DatabaseHelper.tableQuotations,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<CarQuotation> _saveQuotationToPrefs(CarQuotation quotation) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await _getAllQuotationsFromPrefs();

    final CarQuotation saved;
    if (quotation.id != null) {
      final idx = list.indexWhere((q) => q.id == quotation.id);
      if (idx >= 0) {
        list[idx] = quotation;
      } else {
        list.add(quotation);
      }
      saved = quotation;
    } else {
      final nextId = prefs.getInt(_prefsNextIdKey) ?? 1;
      await prefs.setInt(_prefsNextIdKey, nextId + 1);
      saved = quotation.copyWith(id: nextId);
      list.add(saved);
    }

    list.sort((a, b) {
      final dateCmp = b.createdAt.compareTo(a.createdAt);
      if (dateCmp != 0) return dateCmp;
      return (b.id ?? 0).compareTo(a.id ?? 0);
    });

    final trimmed = list.length > maxHistoryCount
        ? list.sublist(0, maxHistoryCount)
        : list;
    await _persistQuotationsToPrefs(prefs, trimmed);
    return saved;
  }

  Future<List<CarQuotation>> _getAllQuotationsFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsQuotationsKey);
    if (raw == null || raw.isEmpty) return [];

    final decoded = jsonDecode(raw) as List<dynamic>;
    final list = decoded
        .map((e) => CarQuotation.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    list.sort((a, b) {
      final dateCmp = b.createdAt.compareTo(a.createdAt);
      if (dateCmp != 0) return dateCmp;
      return (b.id ?? 0).compareTo(a.id ?? 0);
    });
    if (list.length > maxHistoryCount) {
      return list.sublist(0, maxHistoryCount);
    }
    return list;
  }

  Future<void> _persistQuotationsToPrefs(
    SharedPreferences prefs,
    List<CarQuotation> list,
  ) async {
    final encoded = jsonEncode(list.map((q) => q.toMap()).toList());
    await prefs.setString(_prefsQuotationsKey, encoded);
  }

  Future<List<QuotationExtraRow>> getSavedTableFormat() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsSavedFormatKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((m) => QuotationExtraRow.fromMap(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveTableFormat(List<QuotationExtraRow> rows) async {
    final prefs = await SharedPreferences.getInstance();
    final sanitized = rows
        .where((r) => r.label.trim().isNotEmpty)
        .map((r) => QuotationExtraRow(label: r.label.trim(), amount: r.amount))
        .toList();
    final encoded = jsonEncode(sanitized.map((r) => r.toMap()).toList());
    await prefs.setString(_prefsSavedFormatKey, encoded);
  }
}
