import 'contract_values.dart';
import 'json_parsing.dart';

final class UserCardState {
  factory UserCardState({
    required String userId,
    required String cardKey,
    required int familiarity,
    bool? isMastered,
    bool isDeletedGlobal = false,
    DateTime? lastStudiedAt,
    required DateTime updatedAt,
    SyncStatus syncStatus = SyncStatus.synced,
  }) {
    final normalized = requireIntRange(
      familiarity,
      key: 'familiarity',
      min: 0,
      max: 10,
    );
    return UserCardState._(
      userId: readString({'user_id': userId}, 'user_id'),
      cardKey: requireFrenchCardKey(cardKey),
      familiarity: normalized,
      isMastered: normalized == 10 ? true : (isMastered ?? false),
      isDeletedGlobal: isDeletedGlobal,
      lastStudiedAt: lastStudiedAt?.toUtc(),
      updatedAt: updatedAt.toUtc(),
      syncStatus: syncStatus,
    );
  }

  factory UserCardState.fromJson(JsonMap json) {
    return UserCardState(
      userId: readString(json, 'user_id'),
      cardKey: readString(json, 'card_key'),
      familiarity: readInt(json, 'familiarity', min: 0, max: 10),
      isMastered: readOptionalBool(json, 'is_mastered') ??
          readOptionalBool(json, 'mastered'),
      isDeletedGlobal: readOptionalBool(json, 'is_deleted_global') ??
          readOptionalBool(json, 'deleted') ??
          false,
      lastStudiedAt: readOptionalDateTime(json, 'last_studied_at'),
      updatedAt: readDateTime(json, 'updated_at'),
      syncStatus: SyncStatus.parse(
        readString(json, 'sync_status', defaultValue: SyncStatus.synced.value),
      ),
    );
  }

  factory UserCardState.fromSyncJson(
    JsonMap json, {
    required String userId,
    SyncStatus syncStatus = SyncStatus.synced,
  }) {
    return UserCardState(
      userId: userId,
      cardKey: readString(json, 'card_key'),
      familiarity: readInt(json, 'familiarity', min: 0, max: 10),
      isMastered: readOptionalBool(json, 'is_mastered') ??
          readOptionalBool(json, 'mastered'),
      isDeletedGlobal: readOptionalBool(json, 'is_deleted_global') ??
          readOptionalBool(json, 'deleted') ??
          false,
      lastStudiedAt: readOptionalDateTime(json, 'last_studied_at'),
      updatedAt: readDateTime(json, 'updated_at'),
      syncStatus: syncStatus,
    );
  }

  const UserCardState._({
    required this.userId,
    required this.cardKey,
    required this.familiarity,
    required this.isMastered,
    required this.isDeletedGlobal,
    required this.lastStudiedAt,
    required this.updatedAt,
    required this.syncStatus,
  });

  final String userId;
  final String cardKey;
  final int familiarity;
  final bool isMastered;
  final bool isDeletedGlobal;
  final DateTime? lastStudiedAt;
  final DateTime updatedAt;
  final SyncStatus syncStatus;

  JsonMap toJson() => withoutNulls({
        'user_id': userId,
        'card_key': cardKey,
        'familiarity': familiarity,
        'is_mastered': isMastered,
        'is_deleted_global': isDeletedGlobal,
        'last_studied_at':
            lastStudiedAt == null ? null : writeDateTime(lastStudiedAt!),
        'updated_at': writeDateTime(updatedAt),
        'sync_status': syncStatus.value,
      });

  JsonMap toSyncJson() => withoutNulls({
        'card_key': cardKey,
        'familiarity': familiarity,
        'is_mastered': isMastered,
        'is_deleted_global': isDeletedGlobal,
        'last_studied_at':
            lastStudiedAt == null ? null : writeDateTime(lastStudiedAt!),
        'updated_at': writeDateTime(updatedAt),
      });
}

final class UserGroupRemoval {
  factory UserGroupRemoval({
    required String userId,
    required String groupId,
    required String cardKey,
    required bool isRemoved,
    required DateTime updatedAt,
  }) {
    return UserGroupRemoval._(
      userId: readString({'user_id': userId}, 'user_id'),
      groupId: readString({'group_id': groupId}, 'group_id'),
      cardKey: requireFrenchCardKey(cardKey),
      isRemoved: isRemoved,
      updatedAt: updatedAt.toUtc(),
    );
  }

  factory UserGroupRemoval.fromJson(JsonMap json, {String? userId}) {
    return UserGroupRemoval(
      userId: userId ?? readString(json, 'user_id'),
      groupId: readStringAlias(json, const ['group_id', 'mobile_group_id']),
      cardKey: readString(json, 'card_key'),
      isRemoved: readOptionalBool(json, 'is_removed') ??
          readOptionalBool(json, 'removed') ??
          false,
      updatedAt: readDateTime(json, 'updated_at'),
    );
  }

  const UserGroupRemoval._({
    required this.userId,
    required this.groupId,
    required this.cardKey,
    required this.isRemoved,
    required this.updatedAt,
  });

  final String userId;
  final String groupId;
  final String cardKey;
  final bool isRemoved;
  final DateTime updatedAt;

  JsonMap toJson() => {
        'user_id': userId,
        'group_id': groupId,
        'card_key': cardKey,
        'is_removed': isRemoved,
        'updated_at': writeDateTime(updatedAt),
      };

  JsonMap toSyncJson() => {
        'group_id': groupId,
        'card_key': cardKey,
        'is_removed': isRemoved,
        'updated_at': writeDateTime(updatedAt),
      };
}

final class UserElementVisibilityState {
  factory UserElementVisibilityState({
    required String userId,
    required String cardKey,
    required String elementKey,
    required bool isVisible,
    required DateTime updatedAt,
  }) {
    return UserElementVisibilityState._(
      userId: readString({'user_id': userId}, 'user_id'),
      cardKey: requireFrenchCardKey(cardKey),
      elementKey: ElementKeys.requireAccepted(elementKey),
      isVisible: isVisible,
      updatedAt: updatedAt.toUtc(),
    );
  }

  factory UserElementVisibilityState.fromJson(
    JsonMap json, {
    String? userId,
  }) {
    return UserElementVisibilityState(
      userId: userId ?? readString(json, 'user_id'),
      cardKey: readString(json, 'card_key'),
      elementKey: readString(json, 'element_key'),
      isVisible: readOptionalBool(json, 'is_visible') ??
          readOptionalBool(json, 'visible') ??
          false,
      updatedAt: readDateTime(json, 'updated_at'),
    );
  }

  const UserElementVisibilityState._({
    required this.userId,
    required this.cardKey,
    required this.elementKey,
    required this.isVisible,
    required this.updatedAt,
  });

  final String userId;
  final String cardKey;
  final String elementKey;
  final bool isVisible;
  final DateTime updatedAt;

  JsonMap toJson() => {
        'user_id': userId,
        'card_key': cardKey,
        'element_key': elementKey,
        'is_visible': isVisible,
        'updated_at': writeDateTime(updatedAt),
      };

  JsonMap toSyncJson() => {
        'card_key': cardKey,
        'element_key': elementKey,
        'is_visible': isVisible,
        'updated_at': writeDateTime(updatedAt),
      };
}

final class UserImageState {
  factory UserImageState({
    required String userId,
    required String cardKey,
    required int currentImageIndex,
    required DateTime updatedAt,
  }) {
    return UserImageState._(
      userId: readString({'user_id': userId}, 'user_id'),
      cardKey: requireFrenchCardKey(cardKey),
      currentImageIndex: requireIntRange(
        currentImageIndex,
        key: 'current_image_index',
        min: 0,
      ),
      updatedAt: updatedAt.toUtc(),
    );
  }

  factory UserImageState.fromJson(JsonMap json, {String? userId}) {
    return UserImageState(
      userId: userId ?? readString(json, 'user_id'),
      cardKey: readString(json, 'card_key'),
      currentImageIndex: readOptionalInt(json, 'current_image_index', min: 0) ??
          readOptionalInt(json, 'active_image_index', min: 0) ??
          0,
      updatedAt: readDateTime(json, 'updated_at'),
    );
  }

  const UserImageState._({
    required this.userId,
    required this.cardKey,
    required this.currentImageIndex,
    required this.updatedAt,
  });

  final String userId;
  final String cardKey;
  final int currentImageIndex;
  final DateTime updatedAt;

  JsonMap toJson() => {
        'user_id': userId,
        'card_key': cardKey,
        'current_image_index': currentImageIndex,
        'updated_at': writeDateTime(updatedAt),
      };

  JsonMap toSyncJson() => {
        'card_key': cardKey,
        'current_image_index': currentImageIndex,
        'updated_at': writeDateTime(updatedAt),
      };
}

final class UserTextOverride {
  factory UserTextOverride({
    required String userId,
    required String cardKey,
    required String fieldKey,
    required String? overrideText,
    required DateTime updatedAt,
  }) {
    return UserTextOverride._(
      userId: readString({'user_id': userId}, 'user_id'),
      cardKey: requireFrenchCardKey(cardKey),
      fieldKey: EditableFieldKeys.requireAllowed(fieldKey),
      overrideText: overrideText,
      updatedAt: updatedAt.toUtc(),
    );
  }

  factory UserTextOverride.fromJson(JsonMap json, {String? userId}) {
    return UserTextOverride(
      userId: userId ?? readString(json, 'user_id'),
      cardKey: readString(json, 'card_key'),
      fieldKey: readString(json, 'field_key'),
      overrideText: readOptionalString(json, 'override_text'),
      updatedAt: readDateTime(json, 'updated_at'),
    );
  }

  const UserTextOverride._({
    required this.userId,
    required this.cardKey,
    required this.fieldKey,
    required this.overrideText,
    required this.updatedAt,
  });

  final String userId;
  final String cardKey;
  final String fieldKey;
  final String? overrideText;
  final DateTime updatedAt;

  JsonMap toJson() => withoutNulls({
        'user_id': userId,
        'card_key': cardKey,
        'field_key': fieldKey,
        'override_text': overrideText,
        'updated_at': writeDateTime(updatedAt),
      });

  JsonMap toSyncJson() => withoutNulls({
        'card_key': cardKey,
        'field_key': fieldKey,
        'override_text': overrideText,
        'updated_at': writeDateTime(updatedAt),
      });
}
