import 'package:flutter_test/flutter_test.dart';
import 'package:sis_attendance/calls.dart';

void main() {
  test('a call opens its own meeting, not whichever has the highest number', () async {
    final meetings = {
      3: {'meeting': {'title': 'Voice call · Me', 'status': 'ended'}},
      5: {'meeting': {'title': 'Voice call · Me', 'status': 'live'}},
      9: {'meeting': {'title': 'Weekly review', 'status': 'live'}},
    };
    Future<Map> read(int id) async => meetings[id]!;
    expect(await pickMeeting([9, 5, 3], {3, 9}, 'Voice call · Me', read), 5);
    expect(await pickMeeting([9, 3], {3, 9}, 'Voice call · Me', read), isNull);
  });
}
