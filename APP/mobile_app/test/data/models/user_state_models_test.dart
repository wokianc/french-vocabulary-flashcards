import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/models/models.dart';

void main() {
  group('user state models', () {
    final updatedAt = DateTime.utc(2026, 5, 12, 10);

    test('card state stays keyed by user_id and card_key, not content', () {
      final state = UserCardState.fromJson({
        'user_id': 'user-1',
        'card_key': 'chat_fr',
        'familiarity': 10,
        'is_deleted_global': false,
        'last_studied_at': updatedAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'sync_status': 'pending',
      });

      expect(state.userId, 'user-1');
      expect(state.cardKey, 'chat_fr');
      expect(state.isMastered, isTrue);
      expect(state.toJson(), containsPair('user_id', 'user-1'));
      expect(state.toSyncJson(), isNot(contains('user_id')));
      expect(state.toSyncJson(), containsPair('is_mastered', true));
    });

    test('group removal is the only group-specific user state', () {
      final removal = UserGroupRemoval(
        userId: 'user-1',
        groupId: 'group-food',
        cardKey: 'chat_fr',
        isRemoved: true,
        updatedAt: updatedAt,
      );

      expect(removal.toJson(), containsPair('group_id', 'group-food'));
      expect(removal.toSyncJson(), isNot(contains('user_id')));
      expect(removal.toSyncJson(), containsPair('group_id', 'group-food'));
    });

    test('validates fixed element keys', () {
      final canonical = UserElementVisibilityState(
        userId: 'user-1',
        cardKey: 'chat_fr',
        elementKey: ElementKeys.translationBlock,
        isVisible: false,
        updatedAt: updatedAt,
      );

      expect(canonical.toSyncJson(),
          containsPair('element_key', 'translation_block'));
      expect(
          () => ElementKeys.validate('made_up_element'), throwsFormatException);
    });

    test('image state serializes current image index', () {
      final state = UserImageState(
        userId: 'user-1',
        cardKey: 'chat_fr',
        currentImageIndex: 4,
        updatedAt: updatedAt,
      );

      expect(state.toSyncJson(), containsPair('current_image_index', 4));
    });

    test('text overrides enforce editable field keys', () {
      final override = UserTextOverride(
        userId: 'user-1',
        cardKey: 'chat_fr',
        fieldKey: EditableFieldKeys.zhTranslation,
        overrideText: 'cat zh override',
        updatedAt: updatedAt,
      );

      expect(
          override.toSyncJson(), containsPair('field_key', 'zh_translation'));
      expect(override.toSyncJson(),
          containsPair('override_text', 'cat zh override'));
      expect(() => EditableFieldKeys.validate('gender'), throwsFormatException);
    });
  });
}
