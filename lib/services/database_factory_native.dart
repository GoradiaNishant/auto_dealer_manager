import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

bool _initialized = false;

bool get _isDesktopPlatform =>
    defaultTargetPlatform == TargetPlatform.windows ||
    defaultTargetPlatform == TargetPlatform.linux ||
    defaultTargetPlatform == TargetPlatform.macOS;

void initPlatformDatabaseFactory() {
  if (_initialized) return;
  if (_isDesktopPlatform) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  _initialized = true;
}

Future<String> resolvePlatformDatabasePath(String dbName) async {
  initPlatformDatabaseFactory();
  if (_isDesktopPlatform) {
    String dbDir;
    try {
      final supportDir = await getApplicationSupportDirectory();
      dbDir = supportDir.path;
    } catch (_) {
      dbDir = await getDatabasesPath();
    }
    return p.join(dbDir, dbName);
  }
  final dbDir = await getDatabasesPath();
  return p.join(dbDir, dbName);
}
