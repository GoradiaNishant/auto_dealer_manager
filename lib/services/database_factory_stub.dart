import 'package:sqflite/sqflite.dart';

Future<void> initPlatformDatabaseFactory() async {}

Future<String> resolvePlatformDatabasePath(String dbName) async {
  final dbDir = await getDatabasesPath();
  return '$dbDir/$dbName';
}
