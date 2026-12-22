import 'package:flutter_test/flutter_test.dart';
import 'package:sis_attendance/chat_live.dart';

void main() {
  test('messages are read in order, with mine marked', () {
    final m = messagesFrom({'data': {'messages': [
      {'id': 2, 'body': 'Hi back', 'user_id': 5, 'user': {'name': 'Me'}},
      {'id': 1, 'body': 'Hi', 'user_id': 9, 'user': {'name': 'Sam'}},
    ]}}, 5);
    expect(m.map((e) => e.text), ['Hi', 'Hi back']);
    expect(m.map((e) => e.mine), [false, true]);
    expect(m.first.sender, 'Sam');
  });

  test('odd answers never crash, and a direct thread takes the other name', () {
    expect(messagesFrom(null, 1), isEmpty);
    expect(messagesFrom({'data': 'x'}, 1), isEmpty);
    expect(threadName({'name': '', 'with': {'name': 'Sam'}}), 'Sam');
    expect(threadName({'member_names': 'Sam, Me'}, 'Me'), 'Sam');
    expect(messagesFrom({'data': [{'id': 1, 'body': '', 'deleted': true}]}, 1).single.text, 'Message deleted');
  });
}
