import 'package:flutter_test/flutter_test.dart';
import 'package:sis_attendance/chat_text.dart';

void main() {
  test('a reply is quoted and read back', () {
    final body = quoted('Ali', 'Are we done?', 'Almost');
    expect(parseQuote(body), ('Ali: Are we done?', 'Almost'));
    expect(parseQuote('> not a reply'), (null, '> not a reply'));
  });

  test('mentions', () {
    expect(mentionBeingTyped('hi @Al'), 'Al');
    expect(mentionBeingTyped('a@b.com'), isNull);
    expect(withMention('hi @Al', 'Ali Raza'), 'hi @Ali Raza ');
    expect(mentionParts('ask @Ali Raza now', ['Ali Raza']).map((p) => p.$2), [false, true, false]);
  });

  test('reactions in the shapes a website sends them', () {
    expect(reactionsFrom([{'emoji': '👍', 'user_id': 1}, {'emoji': '👍', 'user_id': 2}], 2)['👍'], (count: 2, mine: true));
    expect(reactionsFrom({'❤️': 3}, 1)['❤️'], (count: 3, mine: false));
    expect(reactionsFrom([{'emoji': '🎉', 'count': 2, 'mine': true}], 1)['🎉'], (count: 2, mine: true));
    expect(reactionsFrom(null, 1), isEmpty);
  });

  test('a call announces itself and is recognised', () {
    expect(callIn(callMessage(7, true)), (id: 7, video: true));
    expect(callIn('see meetings/7'), isNull);
    expect(ringFrom('Voice call · Sara'), (from: 'Sara', video: false));
    expect(ringFrom('Weekly review'), isNull);
  });

  test('who is in a conversation', () {
    final people = <Map>[{'id': 1, 'name': 'Me'}, {'id': 2, 'name': 'Sara'}, {'id': 3, 'name': 'Ali'}];
    expect(memberIds({'type': 'direct', 'with': {'id': 2}}, people, 1), [2]);
    expect(memberNames({'type': 'group', 'member_names': 'Me, Sara, Ali'}, people, 1), ['Sara', 'Ali']);
  });
}
