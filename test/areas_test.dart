import 'package:flutter_test/flutter_test.dart';
import 'package:sis_attendance/actions.dart';
import 'package:sis_attendance/areas.dart';
import 'package:sis_attendance/data_screen.dart';
import 'package:sis_attendance/web_forms.dart';

void main() {
  test('pages are reshaped into the lists the screens show', () {
    final bin = areas['recycle']!.prepare!({'bins': {'leads': {'label': 'Leads', 'rows': [{'id': 1}]}}});
    expect(bin['leads'], hasLength(1));
    final tree = areas['hierarchy']!.prepare!({'columns': [{'team': {'name': 'Tech'}, 'lead': {'name': 'A'}, 'children': [{'user': {'name': 'B'}}]}]});
    expect(tree['Tech'], [{'name': 'A', 'role': null}, {'name': 'B', 'role': null, 'works_under': 'A'}]);
    final t = areas['targets']!.prepare!({'rows': [{'user': {'name': 'A'}, 'jd': null, 'progress': 5, 'kpis': [{'id': 3, 'metric': 'Days'}]}]});
    expect(t['kpis'].single['name'], 'A: Days');
  });

  test('private fields are never listed', () {
    final facts = rowFacts({'name': 'A', 'card_cvv': '1', 'password': 'x', 'api_token': 'y', 'role': 'agent'}).map((f) => f.key);
    expect(facts, ['Role']);
  });

  test('rows are found however they are wrapped, and typed text keeps its lines', () {
    expect(findRows({'bonuses': {'data': [{'id': 1}]}}, ['bonuses']), hasLength(1));
    expect(htmlText('a <b>\nc'), 'a &lt;b&gt;<br>c');
  });
}
