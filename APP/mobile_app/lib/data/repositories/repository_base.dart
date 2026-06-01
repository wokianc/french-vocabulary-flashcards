import 'package:sqflite_common/sqlite_api.dart';

import '../db/app_database.dart';

abstract class RepositoryBase {
  RepositoryBase(this.appDatabase);

  final AppDatabase appDatabase;

  Future<Database> get database => appDatabase.open();
}

int boolToInt(bool value) => value ? 1 : 0;

bool intToBool(Object? value) {
  if (value is bool) {
    return value;
  }
  if (value is int) {
    return value != 0;
  }
  if (value is num) {
    return value != 0;
  }
  if (value is String) {
    return value == '1' || value.toLowerCase() == 'true';
  }
  return false;
}

String iso(DateTime value) => value.toUtc().toIso8601String();
