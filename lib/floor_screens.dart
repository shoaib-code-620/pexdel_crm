// Feedback, Rush Hour and recording leave for somebody.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'actions.dart';
import 'api/api_client.dart';
import 'crm_store.dart';
import 'store.dart';
import 'theme.dart';

class FeedbackScreen extends StatefulWidget {
  final ApiClient client;
  const FeedbackScreen(this.client, {super.key});
  @override
  State<FeedbackScreen> createState() => _FeedbackState();
}

class _FeedbackState extends State<FeedbackScreen> {
  final input = TextEditingController();
  List<Map> messages = const [];
  bool loaded = false, sending = false;
  String? error;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    _load();
    timer = Timer.periodic(const Duration(seconds: 20), (_) => _load());
  }

  @override
  void dispose() {
    timer?.cancel();
    input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await widget.client.get('/web/admin/feedback');
      final d = r is Map && r['data'] is Map ? (r['data'] as Map)['messages'] : null;
      if (mounted) {
        setState(() {
          messages = [for (final m in (d is List ? d : const [])) if (m is Map) m];
          loaded = true;
          error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted && !loaded) setState(() => error = e.message);
    }
  }

  Future<void> _send() async {
    final text = input.text.trim();
    if (text.isEmpty || sending) return;
    setState(() => sending = true);
    if (await send(context, () => widget.client.post('/web/admin/feedback', {'body': text}))) input.clear();
    await _load();
    if (mounted) setState(() => sending = false);
  }

  String _text(Map m) {
    if (m['deleted_at'] != null) return 'Message deleted';
    final body = '${m['body'] ?? ''}';
    final file = m['file_kind'] == null ? '' : '📎 ${m['file_kind']} (open on the website)';
    return [body, file].where((e) => e.isNotEmpty).join('\n');
  }

  String _when(dynamic v) {
    final t = DateTime.tryParse('${v ?? ''}')?.toLocal();
    return t == null ? '' : DateFormat('d MMM, h:mm a').format(t);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        appBar: topBar(context, 'Feedback'),
        body: Column(children: [
          Expanded(
            child: error != null
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(error!)))
                : !loaded
                    ? const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(color: brand))
                    : messages.isEmpty
                        ? const Center(child: Text('No feedback yet.'))
                        : ListView.builder(
                            reverse: true,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: messages.length,
                            itemBuilder: (_, i) {
                              final m = messages[messages.length - 1 - i];
                              return Card(
                                child: ListTile(
                                  title: Text('${m['user'] is Map ? m['user']['name'] : ''}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                                  subtitle: Text('${_text(m)}\n${_when(m['created_at'])}', style: const TextStyle(fontSize: 14)),
                                ),
                              );
                            },
                          ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 100),
            child: Row(children: [
              Expanded(child: TextField(controller: input, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'Write feedback'))),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: sending ? null : _send, icon: const Icon(Icons.send_rounded)),
            ]),
          ),
        ]),
      );
}

class FloorToolsScreen extends StatelessWidget {
  final AppStore s;
  final CrmStore crm;
  const FloorToolsScreen(this.s, this.crm, {super.key});

  Future<void> _rush(BuildContext context, bool start) async {
    String? message;
    if (start) {
      message = await askText(context, 'Start Rush Hour', hint: 'Message for the scoreboard (optional)');
      if (message == null) return;
    } else if (await pickOne(context, 'Stop Rush Hour?', const {'yes': 'Yes, stop it'}) == null) {
      return;
    }
    if (!context.mounted) return;
    await send(context, () => s.client!.post('/web/admin/rush-hour/${start ? 'start' : 'stop'}', {if (message != null && message.isNotEmpty) 'message': message}));
  }

  Future<void> _leave(BuildContext context) async {
    await crm.pull('leave_types');
    if (!context.mounted) return;
    final person = await pickOne(context, 'Leave for', {for (final u in s.users) if (!u.isOwner) u.id: u.name});
    if (person == null || !context.mounted) return;
    final type = await pickOne(context, 'Leave type', {for (final t in crm.list('leave_types')) '${t['id']}': '${t['name']}'});
    if (type == null || !context.mounted) return;
    final now = DateTime.now();
    final range = await showDateRangePicker(context: context, firstDate: DateTime(now.year - 1), lastDate: DateTime(now.year + 1));
    if (range == null || !context.mounted) return;
    final reason = await askText(context, 'Reason', hint: 'Optional');
    if (reason == null || !context.mounted) return;
    final approve = await pickOne(context, 'Approve straight away?', const {'yes': 'Yes, approve it', 'no': 'No, leave it pending'});
    if (approve == null || !context.mounted) return;
    final day = DateFormat('yyyy-MM-dd');
    await send(context, () => s.client!.post('/web/admin/hr/leaves', {
          'user_id': int.tryParse(person) ?? person,
          'leave_type_id': int.tryParse(type) ?? type,
          'start_date': day.format(range.start),
          'end_date': day.format(range.end),
          if (reason.isNotEmpty) 'reason': reason,
          'approve_now': approve == 'yes',
        }));
    await crm.pull('leaves');
  }

  @override
  Widget build(BuildContext context) {
    Widget tile(IconData icon, String title, String sub, VoidCallback onTap) => Card(
          child: ListTile(leading: Icon(icon), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(sub), trailing: const Icon(Icons.chevron_right), onTap: onTap),
        );
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: topBar(context, 'Floor Tools'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 140), children: [
        tile(Icons.bolt, 'Start Rush Hour', 'Shows on the scoreboard for everyone', () => _rush(context, true)),
        tile(Icons.stop_circle_outlined, 'Stop Rush Hour', 'Take the message down', () => _rush(context, false)),
        tile(Icons.event_busy_outlined, 'Record leave', 'Put a leave on somebody’s record', () => _leave(context)),
      ]),
    );
  }
}
