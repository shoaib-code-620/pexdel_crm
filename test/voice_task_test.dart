import 'package:flutter_test/flutter_test.dart';
import 'package:sis_attendance/voice_task.dart';

void main() {
  final now = DateTime(2026, 12, 24); // a Thursday
  final workers = [
    {'id': 1, 'name': 'Faizan', 'department_id': 3},
    {'id': 2, 'name': 'Ali Fiaz', 'department_id': 4},
    {'id': 3, 'name': 'Ali Khan'},
  ];
  final teams = [
    {'id': 3, 'name': 'Web'},
    {'id': 4, 'name': 'SEO'},
  ];

  test('who, what, when and how urgent are read from the words', () {
    final d = draftFrom('Ask Faizan to fix the home page by Friday, it is urgent', workers, teams, now);
    expect(d.person, 1);
    expect(d.team?['id'], 3);
    expect(d.due, DateTime(2026, 12, 25));
    expect(d.priority, 'urgent');
    expect(d.title, 'Fix the home page by Friday, it is urgent');
    expect(d.details, startsWith('Ask Faizan'));
  });

  test('a shared first name is left for the boss to pick', () {
    expect(draftFrom('Ali please update the report', workers, teams, now).person, isNull);
    expect(draftFrom('Ali Fiaz please update the report', workers, teams, now).person, 2);
    expect(draftFrom('Ali Fiaz please update the report', workers, teams, now).title, 'Update the report');
  });

  test('dates said in different ways', () {
    expect(dueFrom('do it tomorrow', now), DateTime(2026, 12, 25));
    expect(dueFrom('by the day after tomorrow', now), DateTime(2026, 12, 26));
    expect(dueFrom('in two weeks', now), DateTime(2027, 1, 7));
    expect(dueFrom('by Thursday', now), DateTime(2026, 12, 31));
    expect(dueFrom('by Monday', now), DateTime(2026, 12, 28));
    expect(dueFrom('no date here', now), isNull);
  });
}
