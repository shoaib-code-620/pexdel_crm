import 'package:flutter_test/flutter_test.dart';
import 'package:sis_attendance/api/module_plug.dart';
import 'package:sis_attendance/modules.dart';

Map<String, dynamic> body(String m, Map<String, dynamic> rec) =>
    ModuleCodec.toServer(Modules.byId(m)!, ModulePlug.endpoints[m]!, rec);

void main() {
  test('headline is sent under the website name, without fields it has no rule for', () {
    expect(body('headlines', {'name': 'Hello', 'message': 'not on the website'}), {'headline': 'Hello', 'is_active': true});
  });

  test('a lead is sent the way the website lead form sends it', () {
    final b = body('leads', {'business_name': 'Acme', 'phone': '123', 'city': 'Austin', 'status': 'Interested', 'email': ''});
    expect(b, {'business_name': 'Acme', 'phone': '123', 'city_name': 'Austin', 'lead_form': 1});
  });

  test('editing sends hidden settings back so nothing is switched off', () {
    final s = body('shifts', {'name': 'Night', 'start_time': '19:00:00', 'end_time': '4:30', 'grace_minutes': 10, 'break_minutes': 30, 'is_active': false});
    expect(s['start_time'], '19:00');
    expect(s['end_time'], '04:30');
    expect(s['is_active'], false);
    final l = body('leave_types', {'name': 'Sick', 'paid': 'Unpaid', 'requires_attachment': true, 'colour': '#ff0000', 'annual_quota': 8, 'monthly_quota': 1});
    expect(l['is_paid'], false);
    expect(l['requires_attachment'], true);
    expect(l['colour'], '#ff0000');
    final mo = body('moments', {'name': 'Break', 'minutes': 15, 'message': 'Back soon', 'tone': '#112233', 'icon': 'fa-mug', 'is_active': 'No'});
    expect(mo['tone'], '#112233');
    expect(mo['icon'], 'fa-mug');
    expect(mo['is_active'], false);
  });

  test('nothing that could wipe card details or files can be edited', () {
    for (final m in ['deals', 'leads', 'email_templates', 'viewrec']) {
      expect(ModulePlug.endpoints[m]!.writes, isNot(contains('edit')), reason: m);
    }
    expect(ModulePlug.endpoints['deals']!.form!.any((f) => f.startsWith('card')), false);
  });
}
