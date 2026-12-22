import 'package:flutter_test/flutter_test.dart';
import 'package:sis_attendance/server_pages.dart';

void main() {
  test('every server page copes with an empty or odd answer', () {
    for (final read in [chatPage, walletPage, recyclePage, hrDashboardPage, workRecordPage, reportsPage, employeesPage, appealsPage]) {
      expect(() => read(null), returnsNormally);
      expect(() => read({'pay': 'x', 'bins': [], 'today': {}, 'report': 1}), returnsNormally);
    }
  });

  test('work record and recycle bin read their rows', () {
    final w = workRecordPage({'report': {'totals': {'revenue': 650}, 'rows': [{'user': {'name': 'Sam'}, 'revenue': 100, 'hours': 7.5}]}});
    expect(w['By person']!.single.title, 'Sam');
    final r = recyclePage({'bins': {'leads': {'label': 'Leads', 'rows': [{'name': 'Old lead'}]}}});
    expect(r['Leads']!.single.title, 'Old lead');
  });
}
