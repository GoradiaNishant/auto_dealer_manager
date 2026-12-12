import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import 'database_factory_stub.dart'
    if (dart.library.io) 'database_factory_native.dart' as platform_db;

class DatabaseHelper {
  DatabaseHelper._internal({this._customPath});

  @visibleForTesting
  factory DatabaseHelper.forTesting({String path = inMemoryDatabasePath}) {
    return DatabaseHelper._internal(customPath: path);
  }

  static final DatabaseHelper instance = DatabaseHelper._internal();

  static const String _dbName = 'auto_dealer_manager.db';
  static const int _dbVersion = 6;

  static const String tableQuotations = 'quotations';
  static const String tableStockItems = 'stock_items';
  static const String tablePriceList = 'price_list_items';

  final String? _customPath;
  Database? _database;

  static void ensureDatabaseFactoryInitialized() {
    if (!kIsWeb) {
      platform_db.initPlatformDatabaseFactory();
    }
  }

  Future<Database> get database async {
    if (kIsWeb) {
      throw UnsupportedError(
        'SQLite database is not used on Web; repositories use SharedPreferences on Web.',
      );
    }
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    ensureDatabaseFactoryInitialized();

    final path = _customPath ??
        await platform_db.resolvePlatformDatabasePath(_dbName);

    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tableQuotations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        car_model TEXT NOT NULL,
        variant TEXT NOT NULL DEFAULT '',
        color TEXT NOT NULL,
        ex_showroom REAL NOT NULL,
        insurance REAL NOT NULL DEFAULT 0,
        rto REAL NOT NULL DEFAULT 0,
        m_tax REAL NOT NULL DEFAULT 0,
        accessories REAL NOT NULL DEFAULT 0,
        sot REAL NOT NULL DEFAULT 0,
        extended_warranty REAL NOT NULL DEFAULT 0,
        fastag REAL NOT NULL DEFAULT 0,
        tcs_percentage REAL NOT NULL DEFAULT 0,
        discount REAL NOT NULL DEFAULT 0,
        extra_rows_json TEXT NOT NULL DEFAULT '[]',
        created_at TEXT NOT NULL
      )
    ''');

    await _createStockItemsTable(db);
    await _createPriceListTable(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 4) {
      // Recreate stock_items with serial_number, customer_location, stock_location,
      // new_trim, and sheet_name while keeping quotations intact.
      await db.execute('DROP TABLE IF EXISTS $tableStockItems');
      await _createStockItemsTable(db);
    }
    if (oldVersion < 5) {
      await _ensureQuotationColumn(
        db,
        'fastag',
        'REAL NOT NULL DEFAULT 0',
      );
      await _ensureQuotationColumn(
        db,
        'extra_rows_json',
        "TEXT NOT NULL DEFAULT '[]'",
      );
      await _createPriceListTable(db);
    }
    if (oldVersion < 6) {
      await _ensureQuotationColumn(
        db,
        'variant',
        "TEXT NOT NULL DEFAULT ''",
      );
    }
  }

  Future<void> _ensureQuotationColumn(
    Database db,
    String columnName,
    String columnDef,
  ) async {
    final columns = await db.rawQuery('PRAGMA table_info($tableQuotations)');
    final exists = columns.any((col) => col['name'] == columnName);
    if (!exists) {
      await db.execute(
        'ALTER TABLE $tableQuotations ADD COLUMN $columnName $columnDef',
      );
    }
  }

  Future<void> _createStockItemsTable(Database db) async {
    await db.execute('''
      CREATE TABLE $tableStockItems (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        serial_number TEXT NOT NULL DEFAULT '',
        model TEXT NOT NULL,
        variant TEXT NOT NULL,
        color TEXT NOT NULL,
        cust_name TEXT NOT NULL DEFAULT '',
        sc_name TEXT NOT NULL DEFAULT '',
        tl_name TEXT NOT NULL DEFAULT '',
        customer_location TEXT NOT NULL DEFAULT '',
        stock_match_date TEXT NOT NULL DEFAULT '',
        stock_match_ageing TEXT NOT NULL DEFAULT '',
        status TEXT NOT NULL DEFAULT '',
        stock_ageing TEXT NOT NULL DEFAULT '',
        stock_location TEXT NOT NULL DEFAULT '',
        new_trim TEXT NOT NULL DEFAULT '',
        sheet_name TEXT NOT NULL DEFAULT ''
      )
    ''');
  }

  Future<void> _createPriceListTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tablePriceList (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        source_file TEXT NOT NULL DEFAULT '',
        effective_date TEXT NOT NULL DEFAULT '',
        model TEXT NOT NULL,
        variant TEXT NOT NULL,
        fuel_type TEXT NOT NULL DEFAULT '',
        transmission TEXT NOT NULL DEFAULT '',
        ex_showroom REAL NOT NULL DEFAULT 0,
        insurance REAL NOT NULL DEFAULT 0,
        rto REAL NOT NULL DEFAULT 0,
        m_tax REAL NOT NULL DEFAULT 0,
        basic_kit REAL NOT NULL DEFAULT 0,
        sot REAL NOT NULL DEFAULT 0,
        ew REAL NOT NULL DEFAULT 0,
        fastag REAL NOT NULL DEFAULT 0,
        tcs_amount REAL NOT NULL DEFAULT 0,
        tcs_percentage REAL NOT NULL DEFAULT 0,
        on_road_price REAL NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL DEFAULT ''
      )
    ''');
  }

  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }
}
