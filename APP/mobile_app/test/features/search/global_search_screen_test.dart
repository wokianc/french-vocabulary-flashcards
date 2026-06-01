import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:french_vocab_mobile/app/app.dart';
import 'package:french_vocab_mobile/features/search/data/global_search_repository.dart';
import 'package:french_vocab_mobile/features/search/domain/global_search_models.dart';

void main() {
  testWidgets('global search renders results and restores recoverable cards', (
    tester,
  ) async {
    final repository = _FakeGlobalSearchRepository();

    await tester.pumpWidget(
      FrenchVocabularyApp(
        globalSearchRepository: repository,
        initialLocation: '/search',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Global Search'), findsOneWidget);
    expect(find.text('Search local library'), findsOneWidget);

    await tester.enterText(find.byType(EditableText), 'cat');
    await tester.pumpAndSettle();

    expect(repository.lastQuery, 'cat');
    expect(find.text('minou'), findsOneWidget);
    expect(find.text('猫咪'), findsOneWidget);
    expect(find.text('Deleted'), findsOneWidget);
    expect(find.text('Animals'), findsOneWidget);

    await tester.tap(find.byTooltip('Restore card'));
    await tester.pumpAndSettle();

    expect(repository.restoreCount, 1);
    expect(find.text('Active'), findsOneWidget);
    expect(find.byTooltip('Restore card'), findsNothing);
  });

  testWidgets('global search fits compact iPhone portrait without overflow', (
    tester,
  ) async {
    final previousOnError = FlutterError.onError;
    final errors = <FlutterErrorDetails>[];
    FlutterError.onError = errors.add;
    addTearDown(() {
      FlutterError.onError = previousOnError;
    });

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      FrenchVocabularyApp(
        globalSearchRepository: _FakeGlobalSearchRepository(),
        initialLocation: '/search',
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(EditableText), 'cat');
    await tester.pumpAndSettle();

    expect(find.text('minou'), findsOneWidget);
    expect(find.byTooltip('Open full card'), findsOneWidget);
    expect(
      errors.where((error) {
        return error.exceptionAsString().contains('overflowed');
      }),
      isEmpty,
    );
  });

  testWidgets('global search restores default snapshot recoverable cards', (
    tester,
  ) async {
    await tester.pumpWidget(FrenchVocabularyApp(initialLocation: '/search'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(EditableText), 'bread');
    await tester.pumpAndSettle();

    expect(find.text('pain'), findsOneWidget);
    expect(find.text('Deleted'), findsOneWidget);
    expect(find.byTooltip('Restore card'), findsOneWidget);

    await tester.tap(find.byTooltip('Restore card'));
    await tester.pumpAndSettle();

    expect(find.text('Active'), findsOneWidget);
    expect(find.byTooltip('Restore card'), findsNothing);
  });

  testWidgets('global search shows a local restore failure state', (
    tester,
  ) async {
    await tester.pumpWidget(
      FrenchVocabularyApp(
        globalSearchRepository: _FakeGlobalSearchRepository(
          throwOnRestore: true,
        ),
        initialLocation: '/search',
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(EditableText), 'cat');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Restore card'));
    await tester.pumpAndSettle();

    expect(find.text('Restore failed locally.'), findsOneWidget);
  });
}

final class _FakeGlobalSearchRepository implements GlobalSearchRepository {
  _FakeGlobalSearchRepository({this.throwOnRestore = false});

  final bool throwOnRestore;
  String? lastQuery;
  int restoreCount = 0;
  bool _restored = false;

  @override
  Future<List<GlobalSearchResult>> search(GlobalSearchQuery query) async {
    lastQuery = query.text;
    if (query.isBlank) {
      return const <GlobalSearchResult>[];
    }
    return <GlobalSearchResult>[
      GlobalSearchResult(
        cardKey: 'chat_fr',
        frenchWord: 'minou',
        translation: '猫咪',
        groupNames: const <String>['Animals'],
        familiarity: 4,
        status: _restored ? SearchCardStatus.active : SearchCardStatus.deleted,
        matchedSnippet: 'English: cat',
      ),
    ];
  }

  @override
  Future<void> restoreCard(GlobalSearchRestoreRequest request) async {
    if (throwOnRestore) {
      throw Exception('restore failed');
    }
    expect(request.userId, 'local-user');
    expect(request.cardKey, 'chat_fr');
    restoreCount += 1;
    _restored = true;
  }
}
