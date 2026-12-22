import 'package:flutter_test/flutter_test.dart';
import 'package:sis_attendance/server_settings.dart';

void main() {
  test('weekly offs are read, and unreadable text is left alone', () {
    expect(weeklyOffs('0,6'), [0, 6]);
    expect(weeklyOffs('["0","6"]'), [0, 6]);
    expect(weeklyOffs(''), isEmpty);
    expect(weeklyOffs('Sunday'), isNull);
  });

  test('saving rules sends the whole website form', () {
    final b = rulesBody({'early_checkin_minutes': 30, 'early_off_minutes': 10, 'half_day_minutes': 240, 'lates_per_off': 3, 'free_signups_per_day': 2,
      'late_deduction_order': 'unpaid', 'leave_approval_flow': 'hr_only', 'half_day_enabled': true, 'require_biometric_clock': false, 'company_id': 1}, [0]);
    expect(b.length, 13);
    expect(b['require_biometric_clock'], false);
    expect(b.containsKey('company_id'), false);
  });

  test('changing the target keeps every other figure', () {
    final b = statsBody({'id': 1, 'monthly_target': '15000.00', 'won_count': 3, 'revenue_trend': '+2%', 'live_update': null}, 20000);
    expect(b, {'monthly_target': 20000, 'won_count': 3, 'revenue_trend': '+2%'});
  });
}
