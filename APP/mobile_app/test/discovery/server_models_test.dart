import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/src/discovery/server_models.dart';

void main() {
  group('M03 server URL normalization', () {
    test('accepts manual local URL with or without scheme', () {
      expect(
        normalizeServerUri('192.168.1.5:8765').toString(),
        'http://192.168.1.5:8765',
      );
      expect(
        normalizeServerUri('http://192.168.1.5:8765/path').toString(),
        'http://192.168.1.5:8765',
      );
    });

    test('rejects unsupported schemes', () {
      expect(
        () => normalizeServerUri('ftp://192.168.1.5:8765'),
        throwsA(isA<ServerConnectionFailure>()),
      );
    });
  });
}
