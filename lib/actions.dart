// Buttons on a record that act on the website, using the developer's documented fields.
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'api/api_client.dart';
import 'crm_store.dart';
import 'data_screen.dart';
import 'web_forms.dart';
import 'theme.dart';

class RecordAction {
  final String label;
  final Future<void> Function(BuildContext context) run;
  const RecordAction(this.label, this.run);
}

void say(BuildContext c, String text) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

/// Ask for a line of text. Null when cancelled.
Future<String?> askText(BuildContext context, String title, {String hint = '', bool required = false, TextInputType? type}) {
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: c, autofocus: true, minLines: 1, maxLines: 4, keyboardType: type, decoration: InputDecoration(hintText: hint)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        TextButton(
            onPressed: () {
              if (required && c.text.trim().isEmpty) return;
              Navigator.pop(ctx, c.text.trim());
            },
            child: const Text('OK')),
      ],
    ),
  );
}

Future<String?> pickOne(BuildContext context, String title, Map<String, String> choices) => showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(title: Text(title), children: [
        for (final e in choices.entries) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, e.key), child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(e.value, style: const TextStyle(fontSize: 15)))),
      ]),
    );

Future<String?> pickDateTime(BuildContext context) async {
  final now = DateTime.now();
  final d = await showDatePicker(context: context, firstDate: now, lastDate: now.add(const Duration(days: 365)), initialDate: now);
  if (d == null || !context.mounted) return null;
  final t = await showTimePicker(context: context, initialTime: TimeOfDay.now());
  if (t == null) return null;
  return DateFormat('yyyy-MM-dd HH:mm').format(DateTime(d.year, d.month, d.day, t.hour, t.minute));
}

const clientZones = {
  'America/Los_Angeles': 'Pacific',
  'America/Denver': 'Mountain',
  'America/Chicago': 'Central',
  'America/New_York': 'Eastern',
  'Pacific/Honolulu': 'Hawaii',
};

/// Send one request and report what the server said.
Future<bool> send(BuildContext context, Future<dynamic> Function() call) async {
  try {
    final r = await call();
    final said = r is Map ? '${r['message'] ?? ''}' : '';
    if (context.mounted) say(context, said.isEmpty ? 'Saved on the website' : said);
    return true;
  } on ApiException catch (e) {
    if (context.mounted) say(context, e.message);
    return false;
  }
}

/// A decision on a lead: interested, not interested, waste or call again later.
Future<Map<String, dynamic>?> _decision(BuildContext context, ApiClient client, Map<String, String> choices) async {
  final decision = await pickOne(context, 'What happened?', choices);
  if (decision == null || !context.mounted) return null;
  final body = <String, dynamic>{'decision': decision};
  if (decision == 'reschedule') {
    final at = await pickDateTime(context);
    if (at == null || !context.mounted) return null;
    // the website's own time zone names, with the usual US ones if the list cannot be read
    var zones = clientZones;
    try {
      final listed = await lookup(client, 'timezones');
      if (listed.isNotEmpty) zones = listed;
    } on ApiException catch (_) {}
    if (!context.mounted) return null;
    final zone = await pickOne(context, 'Client time zone', zones);
    if (zone == null || !context.mounted) return null;
    body['scheduled_at'] = at;
    body['client_timezone'] = zone;
  }
  final note = await askText(context, 'Note for the agent', hint: 'Optional');
  if (note == null) return null;
  if (note.isNotEmpty) body['note'] = note;
  return body;
}

List<RecordAction> recordActions(String module, Map<String, dynamic> r, CrmStore crm) {
  final client = crm.client;
  if (client == null || !crm.isLive(module)) return const [];
  final id = '${r['id']}';
  Future<void> post(BuildContext c, String path, Map<String, dynamic> body, {bool put = false}) async {
    await send(c, () => put ? client.put(path, body) : client.post(path, body));
    await crm.pull(module);
  }

  switch (module) {
    case 'leads':
      if (!'${r['status']}'.toLowerCase().contains('pending')) return const [];
      return [
        RecordAction('Review lead', (c) async {
          final body = await _decision(c, client, const {'interested': 'Interested: transfer it', 'not_interested': 'Not interested', 'waste': 'Waste', 'reschedule': 'Call again later'});
          if (body != null && c.mounted) await post(c, '/web/admin/leads/$id/review', body);
        }),
      ];
    case 'transferred':
      return [
        RecordAction('Claim', (c) => post(c, '/web/admin/transferred-leads/$id/claim', {})),
        RecordAction('Won', (c) async {
          final amount = num.tryParse(await askText(c, 'Deal amount (\$)', required: true, type: TextInputType.number) ?? '');
          if (amount == null || !c.mounted) return;
          await post(c, '/web/admin/transferred-leads/$id/stage', {'stage': 'won', 'value': amount});
        }),
        RecordAction('Move stage', (c) async {
          final stage = await pickOne(c, 'Stage', const {'contacted': 'Contacted', 'appointment': 'Appointment', 'proposal': 'Proposal', 'no_show': 'No show', 'lost': 'Lost'});
          if (stage == null || !c.mounted) return;
          final note = await askText(c, 'Note', hint: 'Optional');
          if (note == null || !c.mounted) return;
          await post(c, '/web/admin/transferred-leads/$id/stage', {'stage': stage, if (note.isNotEmpty) 'note': note});
        }),
        RecordAction('Back to pool', (c) => post(c, '/web/admin/transferred-leads/$id/release', {})),
        RecordAction('Proposal sent', (c) => post(c, '/web/admin/transferred-leads/$id/proposal-sent', {})),
        RecordAction('Edit', (c) async {
          await webForm(c, client, 'Edit transfer', '/web/admin/transferred-leads/$id', const [
            Field('customer_name', 'Customer', required: true, from: 'business_name'),
            Field('scheduled_at', 'Call time', kind: Kind.moment),
            Field('status', 'Status', kind: Kind.choice, options: {'Active': 'Active', 'Missed': 'Missed', 'Completed': 'Completed'}),
          ], record: r, put: true);
          await crm.pull(module);
        }),
        RecordAction('Make it a deal', (c) async {
          if (await confirm(c, 'Create a deal from this transfer?', yes: 'Create') && c.mounted) await post(c, '/web/admin/transferred-leads/$id/convert', {});
        }),
        RecordAction('Delete', (c) async {
          if (!await confirm(c, 'Delete this transfer on the website?', yes: 'Delete') || !c.mounted) return;
          await send(c, () => client.delete('/web/admin/transferred-leads/$id'));
          await crm.pull(module);
        }),
        RecordAction('Record outcome', (c) async {
          final body = await _decision(c, client, const {'reschedule': 'Reschedule', 'not_interested': 'Not interested', 'waste': 'Waste'});
          if (body != null && c.mounted) await post(c, '/web/admin/transferred-leads/$id/back', body);
        }),
      ];
    case 'deals':
      return [
        RecordAction('Mark won', (c) async {
          if (await confirm(c, 'Mark this deal as won? The website announces it to the team and opens a support ticket.', yes: 'Mark won') && c.mounted) {
            await post(c, '/web/admin/deals/$id/won', {});
          }
        }),
        RecordAction('Client status', (c) async {
          final v = await pickOne(c, 'Client status', const {
            'active': 'Active', 'on-hold': 'On hold', 'charge-back': 'Charge back', 'case-studies': 'Case studies', 'deactivated': 'Deactivated',
            'win-back': 'Win back', 'dispatched': 'Dispatched', 'pending': 'Pending', 'sales-on-hold': 'Sales on hold',
          });
          if (v != null && c.mounted) await post(c, '/web/admin/support/deals/$id/status', {'client_status': v}, put: true);
        }),
      ];
    case 'email_templates':
      return [
        RecordAction('Edit', (c) async {
          try {
            // the stored HTML itself, so editing does not strip the formatting
            final got = await client.get('/web/admin/email-templates');
            final raw = findRows(got is Map ? got['data'] : null, ['templates']).where((t) => '${t['id']}' == id).firstOrNull;
            if (raw == null || !c.mounted) return;
            await webForm(c, client, 'Edit template', '/web/admin/email-templates/$id', const [
              Field('name', 'Name', required: true, from: 'name'),
              Field('subject', 'Subject', required: true, from: 'subject'),
              Field('body_html', 'Body (HTML)', kind: Kind.long, required: true, from: 'body_html'),
            ], record: raw, put: true);
            await crm.pull(module);
          } on ApiException catch (e) {
            if (c.mounted) say(c, e.message);
          }
        }),
      ];
    case 'training':
      return [
        RecordAction('Comments', (c) async {
          await Navigator.push(c, MaterialPageRoute(builder: (_) => DataScreen(client, Area('Comments', '/web/admin/training/$id/comments', keys: const ['comments'], top: [
                    Tool('Add a comment', (c2, api, _) async {
                      final text = await askText(c2, 'Comment', required: true);
                      if (text != null && c2.mounted) await send(c2, () => api.post('/web/admin/training/$id/comments', {'body': text}));
                    }),
                  ]), pushed: true)));
        }),
      ];
    case 'tickets':
      return [
        RecordAction('Client details', (c) async {
          try {
            // filled with what the website holds now, so nothing is blanked by saving
            final got = await client.get('/web/admin/support/tickets/$id');
            final d = got is Map && got['data'] is Map ? got['data'] as Map : const {};
            final ticket = d['ticket'] is Map ? d['ticket'] as Map : d;
            final deal = ticket['deal'] is Map ? ticket['deal'] as Map : d['deal'] is Map ? d['deal'] as Map : null;
            if (!c.mounted) return;
            if (deal == null) return say(c, 'Open this client on the website: their details did not come through.');
            await webForm(c, client, 'Client details', '/web/admin/support/tickets/$id/client', const [
              Field('business_owner_name', 'Owner name', from: 'business_owner_name'),
              Field('business_number', 'Business phone', from: 'business_number'),
              Field('personal_number', 'Personal phone', from: 'personal_number'),
              Field('business_email', 'Email', from: 'business_email'),
            ], record: deal, put: true);
          } on ApiException catch (e) {
            if (c.mounted) say(c, e.message);
          }
        }),
        RecordAction('Add note', (c) async {
          final note = await askText(c, 'Support note', required: true);
          if (note != null && c.mounted) await post(c, '/web/admin/support/tickets/$id/note', {'note': note});
        }),
      ];
  }
  return const [];
}

/// Buttons for a whole page rather than one record.
List<RecordAction> moduleTools(String module, CrmStore crm) {
  final client = crm.client;
  if (client == null || !crm.isLive(module)) return const [];
  Future<void> form(BuildContext c, String title, String path, List<Field> fields, {Map<String, dynamic> Function(Map<String, dynamic>)? shape}) async {
    if (await webForm(c, client, title, path, fields, shape: shape)) await crm.pull(module);
  }

  return [
    if (module == 'transferred')
      RecordAction('New transfer', (c) => form(c, 'New transfer', '/web/admin/transferred-leads', const [
            Field('customer_name', 'Customer', required: true),
            Field('scheduled_at', 'Call time', kind: Kind.moment, required: true),
            Field('agent_id', 'Agent', kind: Kind.choice, lookup: 'users'),
            Field('closer_id', 'Closer', kind: Kind.choice, lookup: 'users'),
          ])),
    if (module == 'leads') RecordAction('Import CSV', (c) => form(c, 'Import leads', '/web/admin/leads/import', const [Field('file', 'CSV file', kind: Kind.file, required: true)])),
    if (module == 'emails')
      RecordAction('Write an email', (c) => form(c, 'New email', '/web/admin/emails/send', const [
            Field('to_address', 'To', required: true),
            Field('subject', 'Subject', required: true),
            Field('body_html', 'Message', kind: Kind.long, required: true),
          ], shape: (b) => {...b, 'body_html': htmlText('${b['body_html']}')})),
  ];
}

/// Typed text as the HTML the website expects, line breaks kept.
String htmlText(String s) => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('\n', '<br>');

class ActionButtons extends StatelessWidget {
  final List<RecordAction> actions;
  final BuildContext host;
  const ActionButtons(this.actions, this.host, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final a in actions)
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: butter, foregroundColor: ink),
              onPressed: () {
                Navigator.pop(context); // close the record, then work on the screen behind it
                a.run(host);
              },
              child: Text(a.label),
            ),
        ]),
      );
}
