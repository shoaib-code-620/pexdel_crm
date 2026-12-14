import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sis_attendance/charts.dart';
import 'package:sis_attendance/crm_store.dart';

void main() {
  Future<CrmStore> fresh([Map<String, Object> seed = const {}]) async {
    SharedPreferences.setMockInitialValues(seed);
    final c = CrmStore();
    await c.init();
    return c;
  }

  test('the live build starts with no invented deals, leads or team members', () async {
    final c = await fresh();
    expect(c.list('deals'), isEmpty);
    expect(c.list('leads'), isEmpty);
    expect(c.list('team'), isEmpty);
    expect(c.list('departments'), isNotEmpty); // lookup lists still get sensible defaults
  });

  test('dashboard starts with every section in the default order', () async {
    final c = await fresh();
    expect(c.dashOrder, CrmStore.dashSections);
    expect(c.dashHidden, isEmpty);
  });

  test('a dragged order, hidden blocks and chart choices survive a restart', () async {
    final c = await fresh();
    c.setDashOrder([...CrmStore.dashSections.reversed]);
    c.toggleDash('recent');
    c.setChart('chart1', metric: 'leads', kind: 'bar', months: 12);
    final saved = await SharedPreferences.getInstance();
    final again = await fresh({'crm_layout': saved.getString('crm_layout')!});
    expect(again.dashOrder.first, 'announce');
    expect(again.dashHidden, {'recent'});
    expect(again.charts['chart1'], {'metric': 'leads', 'kind': 'bar', 'months': 12});
  });

  test('a new dashboard block added later still appears for old layouts', () async {
    final c = await fresh({'crm_layout': '{"order":["floor","target"],"hidden":[],"charts":{},"manual":{}}'});
    expect(c.dashOrder.first, 'floor');
    expect(c.dashOrder.toSet(), CrmStore.dashSections.toSet());
  });

  test('a damaged layout falls back to the defaults', () async {
    final c = await fresh({'crm_layout': 'not json'});
    expect(c.dashOrder, CrmStore.dashSections);
  });

  test('manual order puts dragged rows first and new records last', () async {
    final c = await fresh();
    final rows = [{'id': 'a'}, {'id': 'b'}, {'id': 'c'}];
    c.setManualOrder('leads', ['c', 'a']);
    expect(c.inManualOrder('leads', rows).map((r) => r['id']).toList(), ['c', 'a', 'b']);
    expect(c.inManualOrder('deals', rows).map((r) => r['id']).toList(), ['a', 'b', 'c']);
  });

  test('chart metrics count deals and revenue by month', () async {
    final c = await fresh();
    final m = DateTime(2026, 12, 1);
    c.list('deals').clear();
    c.list('deals').addAll([
      {'id': '1', 'status': 'WON', 'value': 1000, 'createdAt': '2026-12-03T10:00:00'},
      {'id': '2', 'status': 'WON', 'value': 3000, 'createdAt': '2026-12-20T10:00:00'},
      {'id': '3', 'status': 'LOST', 'value': 500, 'createdAt': '2026-12-21T10:00:00'},
    ]);
    expect(metricValue(c, 'revenue', m), 4000);
    expect(metricValue(c, 'deals', m), 2);
    expect(metricValue(c, 'avg', m), 2000);
    expect(metricValue(c, 'revenue', DateTime(2026, 11, 1)), 0);
  });
}
