import 'package:intl/intl.dart';
import 'crm_store.dart';
import 'models.dart';
import 'store.dart';

/// Attendance + salary maths driven by the HR rules (shift, grace, half day, lates per deduction).
/// This approximates the CRM's payroll; replace with the API's computed values when connected.
class PayStat {
  int workingDays = 0, elapsed = 0, present = 0, late = 0, halfDays = 0, absent = 0, leaveDays = 0;
  double hours = 0, perDay = 0, deductionDays = 0, net = 0, salary = 0;

  /// Build from the server's /attendance/summary so numbers match the website.
  static PayStat fromServer(Map<String, dynamic> j) {
    num n(String k) => j[k] is num ? j[k] as num : num.tryParse('${j[k] ?? 0}') ?? 0;
    return PayStat()
      ..workingDays = n('working_days').toInt()
      ..elapsed = (n('present_days') + n('half_days') + n('absent_days') + n('leave_days')).toInt()
      ..present = n('present_days').toInt()
      ..late = n('late_days').toInt()
      ..halfDays = n('half_days').toInt()
      ..absent = n('absent_days').toInt()
      ..leaveDays = n('leave_days').toInt()
      ..hours = n('hours_worked').toDouble()
      ..perDay = n('per_day').toDouble()
      ..deductionDays = n('late_deducted_days').toDouble()
      ..net = n('net_salary').toDouble()
      ..salary = n('monthly_salary').toDouble();
  }
}

class Payroll {
  static int _mins(String hhmm) {
    final p = hhmm.split(':');
    return (int.tryParse(p[0]) ?? 0) * 60 + (p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0);
  }

  static bool isWeeklyOff(CrmStore crm, DateTime d) => (crm.rules['weekly_offs'] as List).contains(d.weekday % 7);

  static bool isHoliday(CrmStore crm, DateTime d) {
    final k = DateFormat('yyyy-MM-dd').format(d);
    return crm.list('holidays').any((h) => '${h['start_date']}'.compareTo(k) <= 0 && ('${h['end_date']}'.isEmpty ? '${h['start_date']}' : '${h['end_date']}').compareTo(k) >= 0);
  }

  static bool isOffDay(CrmStore crm, DateTime d) => isWeeklyOff(crm, d) || isHoliday(crm, d);

  /// Late = clock-in after shift start + grace.
  static bool isLate(CrmStore crm, Attendance a) {
    final limit = _mins('${crm.rules['shift_start']}') + (crm.rules['grace_minutes'] as num).toInt();
    return a.clockIn.hour * 60 + a.clockIn.minute > limit;
  }

  /// 'P' present, 'L' late, 'HD' half day, 'A' absent, 'LV' leave, 'W' off day, '-' future
  static String dayCode(AppStore s, CrmStore crm, AppUser u, DateTime day) {
    if (day.isAfter(DateTime.now())) return '-';
    final key = DateFormat('yyyy-MM-dd').format(day);
    final rec = s.attendance.where((a) => a.userId == u.id && a.date == key).firstOrNull;
    if (rec != null) {
      final mins = rec.workedTime.inMinutes;
      if (rec.clockOut != null && mins < (crm.rules['half_day_minutes'] as num)) return 'HD';
      return isLate(crm, rec) ? 'L' : 'P';
    }
    if (isOffDay(crm, day)) return 'W';
    if (_onLeave(crm, u, key)) return 'LV';
    return 'A';
  }

  static bool _onLeave(CrmStore crm, AppUser u, String key) => crm.list('leaves').any((l) =>
      l['user'] == u.name && l['status'] == 'Approved' && '${l['start_date']}'.compareTo(key) <= 0 && '${l['end_date']}'.compareTo(key) >= 0);

  static PayStat month(AppStore s, CrmStore crm, AppUser u, DateTime m) {
    if (s.remote) {
      final k = DateFormat('yyyy-MM').format(m);
      final cached = s.summaries['${u.id}|$k'];
      s.ensureSummary(u.id, k);
      if (cached != null) return cached;
    }
    final st = PayStat()..salary = u.salary;
    final last = DateTime(m.year, m.month + 1, 0).day;
    for (var d = 1; d <= last; d++) {
      final day = DateTime(m.year, m.month, d);
      if (!isOffDay(crm, day)) st.workingDays++;
      final c = dayCode(s, crm, u, day);
      if (c == '-' ) continue;
      if (!isOffDay(crm, day)) st.elapsed++;
      switch (c) {
        case 'P': st.present++;
        case 'L': st.present++; st.late++;
        case 'HD': st.halfDays++;
        case 'A': st.absent++;
        case 'LV': st.leaveDays++;
      }
    }
    final key = DateFormat('yyyy-MM').format(m);
    st.hours = s.attendance.where((a) => a.userId == u.id && a.date.startsWith(key)).fold(0.0, (a, r) => a + r.workedTime.inMinutes / 60);
    st.perDay = st.workingDays == 0 ? 0 : u.salary / st.workingDays;
    final per = (crm.rules['lates_per_deduction'] as num).toInt();
    st.deductionDays = per <= 0 ? 0 : (st.late ~/ per).toDouble();
    final credited = st.present + st.halfDays * 0.5 + st.leaveDays - st.deductionDays;
    st.net = (credited < 0 ? 0 : credited) * st.perDay;
    return st;
  }
}
