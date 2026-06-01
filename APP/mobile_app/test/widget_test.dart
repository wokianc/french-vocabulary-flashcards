import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/app/app.dart';

void main() {
  testWidgets('app shell starts on the group home surface', (tester) async {
    await tester.pumpWidget(FrenchVocabularyApp());
    await tester.pumpAndSettle();

    expect(find.text('French Nouns'), findsOneWidget);
    expect(find.text('Server offline · Local mode'), findsWidgets);
  });
}
