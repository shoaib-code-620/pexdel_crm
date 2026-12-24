import 'package:flutter_test/flutter_test.dart';
import 'package:sis_attendance/assistant_screen.dart';

void main() {
  test('a yes or a no answers the waiting card, a sentence does not', () {
    for (final s in ['haan', 'Yes.', 'theek hai', 'kar do', 'جی ہاں']) {
      expect(saysYes(s), isTrue, reason: s);
    }
    for (final s in ['nahi', 'no', 'rehne do', 'نہیں']) {
      expect(saysNo(s), isTrue, reason: s);
    }
    expect(saysYes('haan lekin kal ki date lagao'), isFalse);
    expect(saysNo('no change the name first'), isFalse);
  });

  test('the answer is read with or without the server wrapping', () {
    expect(answerOf({'reply': 'a'})['reply'], 'a');
    expect(answerOf({'ok': true, 'data': {'reply': 'b'}})['reply'], 'b');
    expect(answerOf({'ok': false, 'message': 'no'})['ok'], false);
  });

  test('the online voice of the right country is chosen', () {
    final voices = [
      {'name': 'gb', 'locale': 'en-GB', 'quality': 'very high', 'network_required': '1'},
      {'name': 'local', 'locale': 'en-US', 'quality': 'high', 'network_required': '0'},
      {'name': 'online', 'locale': 'en_US', 'quality': 'high', 'network_required': '1'},
    ];
    expect(bestVoice(voices, 'en-US')?['name'], 'online');
    expect(bestVoice(voices, 'ur-PK'), isNull);
  });

  test('voices are listed for a language, online ones first, each with its own name', () {
    final list = voicesFor([
      {'name': 'b', 'locale': 'en-US', 'network_required': '0'},
      {'name': 'a', 'locale': 'en-IN', 'network_required': '1'},
      {'name': 'c', 'locale': 'en-IN', 'network_required': '1'},
      {'name': 'u', 'locale': 'ur-PK', 'network_required': '1'},
    ], 'en');
    expect(list.map((v) => v.label), ['India · online 1', 'India · online 2', 'America · on the phone 1']);
  });

  test('English is asked for in the message', () {
    expect(asSent('hello', 'en'), 'hello\n(Reply in English only.)');
    expect(asSent('hello', 'ur'), 'hello');
  });
}
