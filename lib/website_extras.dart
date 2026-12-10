import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'crm_store.dart';
import 'theme.dart';

/// US time zones the floor works with. Offsets are standard-time hours from UTC;
/// daylight saving is applied with the US rule (second Sunday of March to the first Sunday of November).
class _Zone {
  final String name, abbr;
  final int std;
  const _Zone(this.name, this.abbr, this.std);
}

const _zones = [
  _Zone('Eastern', 'ET', -5),
  _Zone('Central', 'CT', -6),
  _Zone('Mountain', 'MT', -7),
  _Zone('Pacific', 'PT', -8),
  _Zone('Alaska', 'AKT', -9),
  _Zone('Hawaii', 'HST', -10),
];

bool _usDst(DateTime utc, int std) {
  DateTime nth(int y, int month, int n) {
    var d = DateTime.utc(y, month, 1);
    while (d.weekday != DateTime.sunday) { d = d.add(const Duration(days: 1)); }
    return d.add(Duration(days: 7 * (n - 1)));
  }
  final start = nth(utc.year, 3, 2).add(Duration(hours: 2 - std));
  final end = nth(utc.year, 11, 1).add(Duration(hours: 2 - (std + 1)));
  return !utc.isBefore(start) && utc.isBefore(end);
}

DateTime _zoneNow(_Zone z) {
  final utc = DateTime.now().toUtc();
  final dst = z.abbr != 'HST' && _usDst(utc, z.std);
  return utc.add(Duration(hours: z.std + (dst ? 1 : 0)));
}

void showTimeZones(BuildContext context) => showModalBottomSheet(context: context, builder: (_) => const _TimeZones());

class _TimeZones extends StatefulWidget {
  const _TimeZones();
  @override
  State<_TimeZones> createState() => _TimeZonesState();
}

class _TimeZonesState extends State<_TimeZones> {
  Timer? _t;
  bool h24 = false;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = DateFormat(h24 ? 'HH:mm:ss' : 'h:mm:ss a');
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: Text('US time zones', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700))),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [ButtonSegment(value: false, label: Text('12H')), ButtonSegment(value: true, label: Text('24H'))],
            selected: {h24},
            onSelectionChanged: (v) => setState(() => h24 = v.first),
          ),
        ]),
        const SizedBox(height: 4),
        const Text('Local time for the clients you are calling.', style: TextStyle(color: Colors.black54)),
        const SizedBox(height: 12),
        for (final z in _zones)
          Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16), border: Border.all(color: hair)),
            child: Row(children: [
              Expanded(child: Text(z.name, style: const TextStyle(fontWeight: FontWeight.w700))),
              Text(f.format(_zoneNow(z)), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, fontFeatures: [FontFeature.tabularFigures()])),
              const SizedBox(width: 8),
              Text(z.abbr, style: const TextStyle(color: Colors.black45, fontWeight: FontWeight.w700, fontSize: 12)),
            ]),
          ),
      ]),
    );
  }
}

/// Global system settings (maintenance mode). Held on the phone until the
/// server publishes /global-settings; then this screen reads and writes it there.
class GlobalSettingsScreen extends StatelessWidget {
  final CrmStore crm;
  const GlobalSettingsScreen(this.crm, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: crm,
        builder: (_, __) => Scaffold(
          backgroundColor: Colors.transparent,
          appBar: topBar(context, 'Global Settings'),
          body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 100), children: [
            const SectionTitle('Maintenance mode'),
            Card(
              child: SwitchListTile(
                contentPadding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
                title: const Text('Enable maintenance mode', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('When on, the whole system is closed to everyone except Super Admins. Use it during upgrades or critical fixes.'),
                value: crm.maintenance,
                activeThumbColor: brand,
                onChanged: (v) => crm.setMaintenance(v),
              ),
            ),
            const Padding(padding: EdgeInsets.fromLTRB(4, 8, 4, 0), child: Text('Preview only: this switch is saved on this phone and does not close the real CRM until the server connection for Global Settings is switched on.', style: TextStyle(color: Colors.black45, fontSize: 12.5, height: 1.4))),
            if (crm.maintenance)
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: blush, borderRadius: BorderRadius.circular(16)),
                child: const Row(children: [
                  Icon(Icons.construction_rounded),
                  SizedBox(width: 12),
                  Expanded(child: Text('Maintenance mode is ON. Only Super Admins can use the CRM.', style: TextStyle(fontWeight: FontWeight.w600))),
                ]),
              ),
            const SectionTitle('System branding'),
            const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('The logo and favicon are changed from the website by a Super Admin. They show here once the server shares them.', style: TextStyle(color: Colors.black54, height: 1.4)))),
          ]),
        ),
      );
}
