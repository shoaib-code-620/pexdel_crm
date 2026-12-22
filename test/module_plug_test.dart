import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sis_attendance/api/api_client.dart';
import 'package:sis_attendance/api/module_plug.dart';
import 'package:sis_attendance/crm_store.dart';
import 'package:sis_attendance/modules.dart';

http.Response json(Object body, [int code = 200]) => http.Response(jsonEncode(body), code, headers: {'content-type': 'application/json'});

void main() {
  const api = ModuleApi('leads');
  final cfg = Modules.leads;

  group('ModuleCodec', () {
    test('finds the list in every common response shape', () {
      expect(ModuleCodec.listFrom({'ok': true, 'data': [{'id': 1}]}).length, 1);
      expect(ModuleCodec.listFrom({'data': {'data': [{'id': 1}, {'id': 2}]}}).length, 2);
      expect(ModuleCodec.listFrom({'data': {'items': [{'id': 1}]}}).length, 1);
      expect(ModuleCodec.listFrom([{'id': 1}]).length, 1);
      expect(ModuleCodec.listFrom({'data': null}), isEmpty);
      expect(ModuleCodec.listFrom('garbage'), isEmpty);
    });

    test('maps a server record: nulls, related records, renamed and snake case dates', () {
      final r = ModuleCodec.fromServer(
        cfg,
        const ModuleApi('leads', rename: {'phone': 'phone_number'}),
        {'id': 7, 'name': 'Davis', 'phone_number': '555', 'trade': {'id': 2, 'name': 'Plumbing'}, 'notes': null, 'created_at': '2026-12-09T10:00:00+05:00', 'extra': 5},
      );
      expect(r['id'], '7');
      expect(r['phone'], '555');
      expect(r['trade'], 'Plumbing');
      expect(r['notes'], '');
      expect(r['createdAt'], '2026-12-09T10:00:00+05:00');
      expect(r.containsKey('extra'), isFalse); // only what a screen shows is stored
      expect(r['email'], ''); // missing fields never become null
    });

    test('Yes/No dropdowns accept booleans and send booleans', () {
      final r = ModuleCodec.fromServer(Modules.moments, const ModuleApi('moments'), {'id': 1, 'is_active': true});
      expect(r['is_active'], 'Yes');
      final body = ModuleCodec.toServer(Modules.moments, const ModuleApi('moments'), {'name': 'x', 'minutes': '5', 'is_active': 'No'});
      expect(body['is_active'], false);
      expect(body['minutes'], 5);
    });

    test('sends only known fields, with renames', () {
      final body = ModuleCodec.toServer(cfg, const ModuleApi('leads', rename: {'phone': 'phone_number'}), {'name': 'A', 'phone': '1', 'createdAt': 'x', 'id': 9});
      expect(body, {'name': 'A', 'phone_number': '1'});
    });
  });


  group('connected to the website mirror', () {
    tearDown(() => ModulePlug.live.clear());

    Future<CrmStore> store(http.Response Function(http.Request) h, List<String> calls, [Map<String, Object> seed = const {}]) async {
      SharedPreferences.setMockInitialValues(seed);
      ModulePlug.live
        ..clear()
        ..add('deals');
      final c = CrmStore();
      await c.init();
      c.client = ApiClient(client: MockClient((r) async {
        calls.add('${r.method} ${r.url.path}');
        return h(r);
      }));
      return c;
    }

    final answer = {
      'ok': true,
      'data': {
        'deals': {
          'data': [
            {'id': 3, 'name': 'Acme', 'value': '900.00', 'status': 'WON', 'closed_by': 'Sam', 'client_status': null,
             'created_at': '2026-12-16T20:14:30.000000Z', 'agent': {'email': 'x@example.com', 'monthly_salary': '50000.00'}},
          ],
          'meta': {'page': 1, 'last_page': 1},
        },
      },
    };

    test('reads the nested list and stores no staff records', () async {
      final calls = <String>[];
      final c = await store((_) => json(answer), calls);
      await c.pull('deals');
      expect(calls, ['GET /crm/api/v1/web/admin/deals']);
      final d = c.list('deals').single;
      expect(d['name'], 'Acme');
      expect(d['id'], '3');
      expect(d.containsKey('agent'), isFalse);
      expect(d['value'], 900);
      expect(c.revenue, 900);
    });

    test('an edit that could blank website fields is never sent', () async {
      final calls = <String>[];
      final c = await store((_) => json(answer), calls);
      await c.pull('deals');
      calls.clear();
      final rec = c.list('deals').single..['name'] = 'Changed on the phone';
      c.update('deals', rec);
      await Future.delayed(const Duration(milliseconds: 50));
      expect(calls.where((x) => !x.startsWith('GET')), isEmpty);
      expect(c.list('deals').single['name'], 'Acme');
    });

    test('add and delete go to the website, then the list is reloaded', () async {
      final calls = <String>[];
      final c = await store((_) => json(answer), calls);
      await c.pull('deals');
      calls.clear();
      c.add('deals', {'name': 'New', 'value': 1});
      await Future.delayed(const Duration(milliseconds: 50));
      c.remove('deals', c.list('deals').first);
      await Future.delayed(const Duration(milliseconds: 50));
      expect(calls, ['POST /crm/api/v1/web/admin/deals', 'GET /crm/api/v1/web/admin/deals', 'DELETE /crm/api/v1/web/admin/deals/3', 'GET /crm/api/v1/web/admin/deals']);
      expect(c.bin, isEmpty);
    });

    test('old phone records are set aside, and a refused account sees an empty list', () async {
      final c = await store((_) => json({'ok': false, 'message': 'No access'}, 403), [], {'crm_v3': true, 'crm_deals': '[{"id":"1","name":"Sample"}]'});
      expect(c.list('deals'), isEmpty);
      await c.pull('deals');
      expect(c.list('deals'), isEmpty);
      expect(c.denied['deals'], 'No access');
    });
  });

  group('CrmStore with a server', () {
    late CrmStore crm;
    late List<String> calls;
    late void Function(String message)? lastError;
    String? error;

    Future<void> setup(http.Response Function(http.Request) handler) async {
      SharedPreferences.setMockInitialValues({});
      calls = [];
      error = null;
      crm = CrmStore();
      await crm.init();
      crm.client = ApiClient(client: MockClient((req) async {
        calls.add('${req.method} ${req.url.path}${req.url.hasQuery ? '?${req.url.query}' : ''}');
        return handler(req);
      }));
      crm.onError = (m) => error = m;
      ModulePlug.live
        ..clear()
        ..add('break_appeals');
    }

    tearDown(() => ModulePlug.live.clear());

    test('a module that is not switched on never calls the server', () async {
      await setup((_) => json({'ok': true, 'data': []}));
      ModulePlug.live.clear();
      await crm.pull('break_appeals');
      crm.add('break_appeals', {'reason': 'Local only'});
      expect(calls, isEmpty);
    });

    test('pull loads every page and replaces the sample data', () async {
      await setup((req) {
        final page = int.parse(req.url.queryParameters['page']!);
        return json({'ok': true, 'data': [{'id': page * 10, 'reason': 'Lead $page'}], 'meta': {'page': page, 'last_page': 3}});
      });
      await crm.pull('break_appeals');
      expect(crm.list('break_appeals').map((e) => e['reason']), ['Lead 1', 'Lead 2', 'Lead 3']);
      expect(calls.length, 3);
    });

    test('a failed or garbled pull keeps the saved data and does not throw', () async {
      await setup((_) => json({'ok': true, 'data': [{'id': 1, 'reason': 'Kept'}], 'meta': {'last_page': 1}}));
      await crm.pull('break_appeals');
      await setup2(crm, (_) => http.Response('<html>oops</html>', 500));
      await crm.pull('break_appeals', quiet: false);
      expect(crm.list('break_appeals').first['reason'], 'Kept');
    });

    test('create posts the record, then shows what the server holds', () async {
      await setup((req) => req.method == 'POST'
          ? json({'ok': true, 'data': {'id': 42, 'reason': 'New', 'created_at': '2026-12-09T10:00:00+05:00'}}, 201)
          : json({'ok': true, 'data': [{'id': 42, 'reason': 'New'}], 'meta': {'last_page': 1}}));
      crm.add('break_appeals', {'reason': 'New', 'phone': '1'});
      await Future.delayed(const Duration(milliseconds: 50));
      expect(calls, contains('POST /crm/api/v1/break-appeals'));
      expect(crm.list('break_appeals').first['id'], '42');
    });

    test('create that the server refuses is not shown and the message is shown', () async {
      await setup((_) => json({'ok': false, 'message': 'Invalid', 'errors': {'reason': ['The name field is required.']}}, 422));
      final before = crm.list('break_appeals').length;
      crm.add('break_appeals', {'reason': ''});
      await Future.delayed(const Duration(milliseconds: 50));
      expect(crm.list('break_appeals').length, before);
      expect(error, isNotNull);
    });

    test('a refused edit reloads the real data', () async {
      var phase = 0;
      await setup((req) {
        if (req.method == 'PUT') return json({'ok': false, 'message': 'No permission', 'code': 'no_permission'}, 403);
        phase++;
        return json({'ok': true, 'data': [{'id': 1, 'reason': 'Server value'}], 'meta': {'last_page': 1}});
      });
      await crm.pull('break_appeals');
      final rec = crm.list('break_appeals').first;
      rec['reason'] = 'Edited on phone';
      crm.update('break_appeals', rec);
      await Future.delayed(const Duration(milliseconds: 100));
      expect(crm.list('break_appeals').first['reason'], 'Server value');
      expect(error, 'No permission');
      expect(phase, greaterThanOrEqualTo(2));
    });
  });
}

Future<void> setup2(CrmStore crm, http.Response Function(http.Request) h) async {
  crm.client = ApiClient(client: MockClient((r) async => h(r)));
}
