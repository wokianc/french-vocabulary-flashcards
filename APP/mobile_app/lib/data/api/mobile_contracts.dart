import '../models/json_parsing.dart';

final class AuthTokenResponse {
  const AuthTokenResponse({
    required this.userId,
    required this.username,
    required this.displayName,
    required this.sessionToken,
    required this.expiresAt,
    required this.activeDeviceCount,
    required this.activeDeviceLimit,
  });

  final String userId;
  final String username;
  final String displayName;
  final String sessionToken;
  final DateTime expiresAt;
  final int activeDeviceCount;
  final int activeDeviceLimit;

  factory AuthTokenResponse.fromJson(JsonMap json) {
    return AuthTokenResponse(
      userId: readString(json, 'user_id'),
      username: readString(json, 'username'),
      displayName: readString(json, 'display_name'),
      sessionToken: readString(json, 'session_token'),
      expiresAt: readDateTime(json, 'expires_at'),
      activeDeviceCount: readInt(json, 'active_device_count'),
      activeDeviceLimit: readInt(json, 'active_device_limit'),
    );
  }

  JsonMap toJson() => {
        'user_id': userId,
        'username': username,
        'display_name': displayName,
        'session_token': sessionToken,
        'expires_at': writeDateTime(expiresAt),
        'active_device_count': activeDeviceCount,
        'active_device_limit': activeDeviceLimit,
      };
}

final class LibraryManifest {
  const LibraryManifest({
    required this.libraryId,
    required this.libraryVersion,
    required this.libraryName,
    required this.createdAt,
    required this.groupCount,
    required this.cardCount,
    required this.assetCount,
    required this.bundleUrl,
    required this.bundleSha256,
    required this.bundleSizeBytes,
    required this.formatVersion,
    required this.contentDatabase,
  });

  final String libraryId;
  final String libraryVersion;
  final String libraryName;
  final DateTime createdAt;
  final int groupCount;
  final int cardCount;
  final int assetCount;
  final String? bundleUrl;
  final String? bundleSha256;
  final int bundleSizeBytes;
  final String formatVersion;
  final String contentDatabase;

  String get version => libraryVersion;

  factory LibraryManifest.fromJson(JsonMap json) {
    return LibraryManifest(
      libraryId: readString(json, 'library_id'),
      libraryVersion: readStringAlias(
        json,
        const ['library_version', 'version'],
      ),
      libraryName: readStringAlias(
        json,
        const ['library_name', 'name'],
        defaultValue: 'French Vocabulary',
      ),
      createdAt: readOptionalDateTime(json, 'created_at') ??
          readOptionalDateTime(json, 'generated_at') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      groupCount: readInt(json, 'group_count', defaultValue: 0),
      cardCount: readInt(json, 'card_count', defaultValue: 0),
      assetCount: readInt(json, 'asset_count', defaultValue: 0),
      bundleUrl: readOptionalString(json, 'bundle_url'),
      bundleSha256: readOptionalString(json, 'bundle_sha256'),
      bundleSizeBytes: readInt(json, 'bundle_size_bytes', defaultValue: 0),
      formatVersion: readString(
        json,
        'format_version',
        defaultValue: 'w12.content-sqlite.v1',
      ),
      contentDatabase: readString(
        json,
        'content_database',
        defaultValue: 'content.sqlite',
      ),
    );
  }

  JsonMap toJson() => withoutNulls({
        'library_id': libraryId,
        'library_version': libraryVersion,
        'library_name': libraryName,
        'created_at': writeDateTime(createdAt),
        'group_count': groupCount,
        'card_count': cardCount,
        'asset_count': assetCount,
        'bundle_url': bundleUrl,
        'bundle_sha256': bundleSha256,
        'bundle_size_bytes': bundleSizeBytes,
        'format_version': formatVersion,
        'content_database': contentDatabase,
      });
}

typedef LibraryManifestResponse = LibraryManifest;

final class LibraryVersionInfo {
  const LibraryVersionInfo({
    required this.hasActiveLibrary,
    required this.libraryId,
    required this.libraryVersion,
    required this.bundleSha256,
    required this.bundleSizeBytes,
  });

  final bool hasActiveLibrary;
  final String? libraryId;
  final String? libraryVersion;
  final String? bundleSha256;
  final int? bundleSizeBytes;

  factory LibraryVersionInfo.fromJson(JsonMap json) {
    return LibraryVersionInfo(
      hasActiveLibrary:
          readBool(json, 'has_active_library', defaultValue: true),
      libraryId: readOptionalString(json, 'library_id'),
      libraryVersion: readOptionalString(json, 'library_version') ??
          readOptionalString(json, 'version'),
      bundleSha256: readOptionalString(json, 'bundle_sha256'),
      bundleSizeBytes: readOptionalInt(json, 'bundle_size_bytes'),
    );
  }
}

final class SyncPushRequest {
  const SyncPushRequest({
    required this.deviceId,
    required this.lastSyncAt,
    required this.changes,
  });

  final String deviceId;
  final DateTime? lastSyncAt;
  final SyncChanges changes;

  JsonMap toJson() => withoutNulls({
        'device_id': deviceId,
        'last_sync_at': lastSyncAt == null ? null : writeDateTime(lastSyncAt!),
        'changes': changes.toJson(),
      });
}

final class SyncChanges {
  const SyncChanges({
    this.userCardState = const <UserCardStateChange>[],
    this.userDeletedCards = const <UserDeletedCardChange>[],
    this.userElementVisibility = const <UserElementVisibilityChange>[],
    this.userImageState = const <UserImageStateChange>[],
    this.userTextOverrides = const <UserTextOverrideChange>[],
    this.userGroupRemovedCards = const <UserGroupRemovedCardChange>[],
  });

  final List<UserCardStateChange> userCardState;
  final List<UserDeletedCardChange> userDeletedCards;
  final List<UserElementVisibilityChange> userElementVisibility;
  final List<UserImageStateChange> userImageState;
  final List<UserTextOverrideChange> userTextOverrides;
  final List<UserGroupRemovedCardChange> userGroupRemovedCards;

  factory SyncChanges.fromJson(JsonMap json) {
    return SyncChanges(
      userCardState: _readChangeList(json, const ['user_card_state'])
          .map(UserCardStateChange.fromJson)
          .toList(growable: false),
      userDeletedCards: _readChangeList(
              json, const ['user_deleted_cards', 'user_deleted_card'])
          .map(UserDeletedCardChange.fromJson)
          .toList(growable: false),
      userElementVisibility: _readChangeList(
        json,
        const ['user_element_visibility'],
      ).map(UserElementVisibilityChange.fromJson).toList(growable: false),
      userImageState: _readChangeList(json, const ['user_image_state'])
          .map(UserImageStateChange.fromJson)
          .toList(growable: false),
      userTextOverrides: _readChangeList(
              json, const ['user_text_overrides', 'user_text_override'])
          .map(UserTextOverrideChange.fromJson)
          .toList(growable: false),
      userGroupRemovedCards: _readChangeList(
        json,
        const ['user_group_removed_cards', 'user_group_removal'],
      ).map(UserGroupRemovedCardChange.fromJson).toList(growable: false),
    );
  }

  JsonMap toJson() => {
        'user_card_state': [
          for (final change in userCardState) change.toJson(),
        ],
        'user_deleted_cards': [
          for (final change in userDeletedCards) change.toJson(),
        ],
        'user_element_visibility': [
          for (final change in userElementVisibility) change.toJson(),
        ],
        'user_image_state': [
          for (final change in userImageState) change.toJson(),
        ],
        'user_text_overrides': [
          for (final change in userTextOverrides) change.toJson(),
        ],
        'user_group_removed_cards': [
          for (final change in userGroupRemovedCards) change.toJson(),
        ],
      };
}

final class UserCardStateChange {
  const UserCardStateChange({
    required this.cardKey,
    required this.familiarity,
    bool? isMastered,
    this.isDeletedGlobal,
    this.lastStudiedAt,
    required this.updatedAt,
  }) : isMastered = isMastered ?? familiarity == 10;

  final String cardKey;
  final int familiarity;
  final bool isMastered;
  final bool? isDeletedGlobal;
  final DateTime? lastStudiedAt;
  final DateTime updatedAt;

  factory UserCardStateChange.fromJson(JsonMap json) {
    return UserCardStateChange(
      cardKey: requireFrenchCardKey(readString(json, 'card_key')),
      familiarity: readInt(json, 'familiarity', min: 0, max: 10),
      isMastered: readOptionalBool(json, 'is_mastered') ??
          readOptionalBool(json, 'mastered'),
      isDeletedGlobal: readOptionalBool(json, 'is_deleted_global') ??
          readOptionalBool(json, 'deleted'),
      lastStudiedAt: readOptionalDateTime(json, 'last_studied_at'),
      updatedAt: readDateTime(json, 'updated_at'),
    );
  }

  JsonMap toJson() => withoutNulls({
        'card_key': cardKey,
        'familiarity': familiarity,
        'is_mastered': isMastered,
        'is_deleted_global': isDeletedGlobal,
        'last_studied_at':
            lastStudiedAt == null ? null : writeDateTime(lastStudiedAt!),
        'updated_at': writeDateTime(updatedAt),
      });
}

final class UserDeletedCardChange {
  const UserDeletedCardChange({
    required this.cardKey,
    required this.isDeletedGlobal,
    required this.updatedAt,
  });

  final String cardKey;
  final bool isDeletedGlobal;
  final DateTime updatedAt;

  factory UserDeletedCardChange.fromJson(JsonMap json) {
    return UserDeletedCardChange(
      cardKey: requireFrenchCardKey(readString(json, 'card_key')),
      isDeletedGlobal: readBool(json, 'is_deleted_global'),
      updatedAt: readDateTime(json, 'updated_at'),
    );
  }

  JsonMap toJson() => {
        'card_key': cardKey,
        'is_deleted_global': isDeletedGlobal,
        'updated_at': writeDateTime(updatedAt),
      };
}

final class UserElementVisibilityChange {
  const UserElementVisibilityChange({
    required this.cardKey,
    required this.elementKey,
    required this.isVisible,
    required this.updatedAt,
  });

  final String cardKey;
  final String elementKey;
  final bool isVisible;
  final DateTime updatedAt;

  factory UserElementVisibilityChange.fromJson(JsonMap json) {
    return UserElementVisibilityChange(
      cardKey: requireFrenchCardKey(readString(json, 'card_key')),
      elementKey: readString(json, 'element_key'),
      isVisible: readBool(json, 'is_visible'),
      updatedAt: readDateTime(json, 'updated_at'),
    );
  }

  JsonMap toJson() => {
        'card_key': cardKey,
        'element_key': elementKey,
        'is_visible': isVisible,
        'updated_at': writeDateTime(updatedAt),
      };
}

final class UserImageStateChange {
  const UserImageStateChange({
    required this.cardKey,
    required this.currentImageIndex,
    required this.updatedAt,
  });

  final String cardKey;
  final int currentImageIndex;
  final DateTime updatedAt;

  factory UserImageStateChange.fromJson(JsonMap json) {
    return UserImageStateChange(
      cardKey: requireFrenchCardKey(readString(json, 'card_key')),
      currentImageIndex:
          readInt(json, 'current_image_index', defaultValue: 0, min: 0),
      updatedAt: readDateTime(json, 'updated_at'),
    );
  }

  JsonMap toJson() => {
        'card_key': cardKey,
        'current_image_index': currentImageIndex,
        'updated_at': writeDateTime(updatedAt),
      };
}

final class UserTextOverrideChange {
  const UserTextOverrideChange({
    required this.cardKey,
    required this.fieldKey,
    required this.overrideText,
    required this.updatedAt,
  });

  final String cardKey;
  final String fieldKey;
  final String? overrideText;
  final DateTime updatedAt;

  factory UserTextOverrideChange.fromJson(JsonMap json) {
    return UserTextOverrideChange(
      cardKey: requireFrenchCardKey(readString(json, 'card_key')),
      fieldKey: readString(json, 'field_key'),
      overrideText: readOptionalString(json, 'override_text'),
      updatedAt: readDateTime(json, 'updated_at'),
    );
  }

  JsonMap toJson() => {
        'card_key': cardKey,
        'field_key': fieldKey,
        'override_text': overrideText,
        'updated_at': writeDateTime(updatedAt),
      };
}

final class UserGroupRemovedCardChange {
  const UserGroupRemovedCardChange({
    required this.groupId,
    required this.cardKey,
    required this.isRemoved,
    required this.updatedAt,
  });

  final String groupId;
  final String cardKey;
  final bool isRemoved;
  final DateTime updatedAt;

  factory UserGroupRemovedCardChange.fromJson(JsonMap json) {
    return UserGroupRemovedCardChange(
      groupId: readString(json, 'group_id'),
      cardKey: requireFrenchCardKey(readString(json, 'card_key')),
      isRemoved: readBool(json, 'is_removed'),
      updatedAt: readDateTime(json, 'updated_at'),
    );
  }

  JsonMap toJson() => {
        'group_id': groupId,
        'card_key': cardKey,
        'is_removed': isRemoved,
        'updated_at': writeDateTime(updatedAt),
      };
}

final class SyncPushResponse {
  const SyncPushResponse({
    required this.acceptedCount,
    required this.rejectedCount,
    required this.ignoredCount,
    required this.serverTime,
    required this.sessionExpiresAt,
    required this.rejections,
  });

  final int acceptedCount;
  final int rejectedCount;
  final int ignoredCount;
  final DateTime serverTime;
  final DateTime? sessionExpiresAt;
  final List<SyncRejection> rejections;

  factory SyncPushResponse.fromJson(JsonMap json) {
    return SyncPushResponse(
      acceptedCount: readInt(json, 'accepted_count', defaultValue: 0),
      rejectedCount: readInt(json, 'rejected_count', defaultValue: 0),
      ignoredCount: readInt(json, 'ignored_count', defaultValue: 0),
      serverTime: readDateTime(json, 'server_time'),
      sessionExpiresAt: readOptionalDateTime(json, 'session_expires_at'),
      rejections: readMapList(json, 'rejections')
          .map(SyncRejection.fromJson)
          .toList(growable: false),
    );
  }
}

final class SyncPullResponse {
  const SyncPullResponse({
    required this.serverTime,
    required this.sessionExpiresAt,
    required this.changes,
  });

  final DateTime serverTime;
  final DateTime? sessionExpiresAt;
  final SyncChanges changes;

  factory SyncPullResponse.fromJson(JsonMap json) {
    return SyncPullResponse(
      serverTime: readDateTime(json, 'server_time'),
      sessionExpiresAt: readOptionalDateTime(json, 'session_expires_at'),
      changes: SyncChanges.fromJson(readMap(json, 'changes')),
    );
  }
}

final class SyncFullResponse {
  const SyncFullResponse({
    required this.push,
    required this.pull,
  });

  final SyncPushResponse push;
  final SyncPullResponse pull;

  factory SyncFullResponse.fromJson(JsonMap json) {
    return SyncFullResponse(
      push: SyncPushResponse.fromJson(readMap(json, 'push')),
      pull: SyncPullResponse.fromJson(readMap(json, 'pull')),
    );
  }
}

final class SyncRejection {
  const SyncRejection({
    required this.entityType,
    required this.entityKey,
    required this.reason,
  });

  final String entityType;
  final String entityKey;
  final String reason;

  factory SyncRejection.fromJson(JsonMap json) {
    return SyncRejection(
      entityType: readStringAlias(json, const ['entity_type', 'type']),
      entityKey: readStringAlias(json, const ['entity_key', 'key']),
      reason: readString(json, 'reason'),
    );
  }
}

List<JsonMap> _readChangeList(JsonMap json, List<String> keys) {
  for (final key in keys) {
    if (json.containsKey(key)) {
      return readMapList(json, key);
    }
  }
  return const <JsonMap>[];
}
