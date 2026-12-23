import 'package:flutter_test/flutter_test.dart';
import 'package:sis_attendance/meeting_room.dart';
import 'package:sis_attendance/meetings_screen.dart';

void main() {
  test('meeting numbers are found however the website mentions them', () {
    expect(meetingIds({'ok': true, 'data': [{'id': 4}]}), [4]);
    expect(meetingIds({'created': [{'type': 'meeting', 'id': 7}]}), [7]);
    expect(meetingIds({'data': {'url': 'https://x/crm/admin/tasks/meetings/9'}}), [9]);
    expect(meetingIds({'data': {'body': '<a href="/admin/tasks/meetings/3">x</a>', 'projects': [{'id': 1}]}}), [3]);
  });

  test('one side gives way when both offer at once', () {
    expect(isPolite(5, 2), isTrue);
    expect(isPolite(2, 5), isFalse);
  });
}
