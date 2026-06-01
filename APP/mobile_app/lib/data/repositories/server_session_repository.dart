import 'package:sqflite/sqflite.dart';

import 'repository_base.dart';

final class ServerSession {
  const ServerSession({
    required this.userId,
    required this.deviceId,
    required this.serverBaseUrl,
    required this.expiresAt,
    required this.lastSuccessfulConnectionAt,
    required this.isLocked,
    required this.secureTokenRef,
    required this.createdAt,
    required this.updatedAt,
  });

  final String userId;
  final String deviceId;
  final String serverBaseUrl;
  final DateTime expiresAt;
  final DateTime? lastSuccessfulConnectionAt;
  final bool isLocked;
  final String? secureTokenRef;
  final DateTime createdAt;
  final DateTime updatedAt;
}

final class ServerSessionRepository extends RepositoryBase {
  ServerSessionRepository(super.appDatabase);

  Future<void> save({
    required String userId,
    required String deviceId,
    required String serverBaseUrl,
    required DateTime expiresAt,
    DateTime? lastSuccessfulConnectionAt,
    String? secureTokenRef,
    bool isLocked = false,
    DateTime? timestamp,
  }) async {
    final db = await database;
    final now = iso(timestamp ?? DateTime.now());
    await db.insert(
      'server_sessions',
      {
        'user_id': userId,
        'device_id': deviceId,
        'server_base_url': serverBaseUrl,
        'expires_at': iso(expiresAt),
        'last_successful_connection_at': lastSuccessfulConnectionAt == null
            ? null
            : iso(lastSuccessfulConnectionAt),
        'is_locked': boolToInt(isLocked),
        'secure_token_ref': secureTokenRef,
        'created_at': now,
        'updated_at': now,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<ServerSession?> get(String userId) async {
    final db = await database;
    final rows = await db.query(
      'server_sessions',
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    final row = rows.single;
    return ServerSession(
      userId: row['user_id']! as String,
      deviceId: row['device_id']! as String,
      serverBaseUrl: row['server_base_url']! as String,
      expiresAt: DateTime.parse(row['expires_at']! as String).toUtc(),
      lastSuccessfulConnectionAt: row['last_successful_connection_at'] == null
          ? null
          : DateTime.parse(
              row['last_successful_connection_at']! as String,
            ).toUtc(),
      isLocked: intToBool(row['is_locked']),
      secureTokenRef: row['secure_token_ref'] as String?,
      createdAt: DateTime.parse(row['created_at']! as String).toUtc(),
      updatedAt: DateTime.parse(row['updated_at']! as String).toUtc(),
    );
  }
}
