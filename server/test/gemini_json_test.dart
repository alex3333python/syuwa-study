import 'package:marela_gemini_proxy/gemini_backend.dart';
import 'package:test/test.dart';

void main() {
  test('parses fenced JSON from a model reply', () {
    const raw = '''
Here is the result
```json
{"mathUnderstanding":"計算は安定","insufficientData":false}
```
''';
    final decoded = GeminiBackend.parseJsonObject(raw);
    expect(decoded['mathUnderstanding'], '計算は安定');
    expect(decoded['insufficientData'], isFalse);
  });

  test('rejects empty replies', () {
    expect(
      () => GeminiBackend.parseJsonObject('   '),
      throwsA(isA<GeminiBackendException>()),
    );
  });
}
