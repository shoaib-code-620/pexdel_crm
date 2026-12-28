// The rest of what a client wants to look up: results, payments, files, meetings, renewals, help.
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme.dart';
import 'data.dart';
import 'more_data.dart';

void openPage(BuildContext context, String title, Widget body) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800))), body: SafeArea(child: body))));

void _note(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

String _n(int v) => NumberFormat.decimalPattern().format(v);
String _change(int now, int before) => '${now >= before ? '▲' : '▼'} ${((now - before).abs() * 100 / before).round()}%';

class ResultsPage extends StatelessWidget {
  final ClientData data;
  const ResultsPage(this.data, {super.key});

  Future<void> _reply(BuildContext context) async {
    const reply = 'Thank you for telling us, and sorry for the wait. We are adding more time between appointments.';
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Suggested reply'),
        content: const Text(reply),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Not now')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Use it'))],
      ),
    );
    if (ok == true) data.changed(() => data.reviewReply = reply);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: data, builder: (context, _) => _body(context));

  Widget _body(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        const Text('This month against last month', style: TextStyle(color: Colors.black54)),
        const SizedBox(height: 8),
        for (final r in results)
          Card(
            child: ListTile(
              title: Text(r.$1),
              subtitle: Text(_n(r.$2), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: ink)),
              trailing: Text(_change(r.$2, r.$3), style: TextStyle(fontWeight: FontWeight.w800, color: r.$2 >= r.$3 ? const Color(0xFF2F7D4F) : const Color(0xFFB83A2E))),
            ),
          ),
        const SectionTitle('Visitors, last six months'),
        SizedBox(
          height: 190,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < months.length; i++)
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Text(_n(visitors[i]), style: const TextStyle(fontSize: 11)),
                  Container(margin: const EdgeInsets.fromLTRB(6, 4, 6, 4), height: 120 * visitors[i] / visitors.reduce((a, b) => a > b ? a : b), decoration: BoxDecoration(color: i == months.length - 1 ? brand : butter, borderRadius: BorderRadius.circular(8))),
                  Text(months[i], style: const TextStyle(fontSize: 12)),
                ]),
              ),
          ]),
        ),
        const SectionTitle('Where you show on Google'),
        for (final k in rankings)
          Card(child: ListTile(title: Text(k.$1), subtitle: Text('Was number ${k.$3}'), trailing: Text('#${k.$2}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)))),
        const SectionTitle('From seen to contacted'),
        for (final f in const [('8,690', 'saw your business'), ('3,480', 'visited your website'), ('96', 'called or wrote to you')])
          Card(child: ListTile(leading: Text(f.$1, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)), title: Text(f.$2))),
        const SectionTitle('New leads'),
        for (final l in data.leads)
          Card(child: ListTile(title: Text(l.about, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(l.how), trailing: l.done ? const StatusChip('Done') : TextButton(onPressed: () => data.changed(() => l.done = true), child: Text(l.action)))),
        const SectionTitle('Latest reviews · 4.8 ★'),
        const Card(child: ListTile(title: Text('“Very friendly staff.”'), subtitle: Text('5 stars'))),
        Card(
          child: ListTile(
            title: const Text('“Had to wait a bit.”'),
            subtitle: Text(data.reviewReply == null ? '3 stars' : 'Your reply: ${data.reviewReply}'),
            trailing: data.reviewReply == null ? TextButton(onPressed: () => _reply(context), child: const Text('Reply')) : null,
          ),
        ),
        const SectionTitle('In plain words'),
        const Text('More people are finding you and more are booking. "Emergency dentist" is now in the top three. Next month we work on "dental implants".'),
      ]);
}

class PaymentsPage extends StatelessWidget {
  const PaymentsPage({super.key});
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        const Tile(
          color: butter,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('TO PAY', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.4)),
            Text('\$600', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
            Text('Due 30 Dec · Website, second stage'),
          ]),
        ),
        const SectionTitle('Invoices'),
        for (final i in invoices)
          Card(
            child: ListTile(
              title: Text('${i.what} · ${i.amount}', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Padding(padding: const EdgeInsets.only(top: 6), child: Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [StatusChip(i.status), Text('${i.number} · ${i.date}')])),
              trailing: IconButton(tooltip: 'Download', icon: const Icon(Icons.download_outlined), onPressed: () => _note(context, 'Sample only: nothing is downloaded in the demo')),
            ),
          ),
      ]);
}

class FilesPage extends StatelessWidget {
  const FilesPage({super.key});
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        for (final group in {for (final f in files) f.$1}) ...[
          SectionTitle(group),
          for (final f in files.where((f) => f.$1 == group))
            Card(child: ListTile(leading: const Icon(Icons.description_outlined), title: Text(f.$2), subtitle: Text(f.$3), onTap: () => _note(context, 'Sample only: no file to open in the demo'))),
        ],
        const SizedBox(height: 12),
        OutlinedButton.icon(onPressed: () => _note(context, 'Sample only: nothing is uploaded in the demo'), icon: const Icon(Icons.upload_file), label: const Text('Send us a file')),
      ]);
}

class MeetingsPage extends StatelessWidget {
  final ClientData data;
  const MeetingsPage(this.data, {super.key});

  Future<void> _book(BuildContext context) async {
    final now = DateTime.now();
    final day = await showDatePicker(context: context, initialDate: now, firstDate: now, lastDate: now.add(const Duration(days: 90)), helpText: 'WHICH DAY SUITS YOU?');
    if (day == null || !context.mounted) return;
    final time = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 11, minute: 0));
    if (time == null || !context.mounted) return;
    data.askMeeting('${DateFormat('d MMM').format(day)} at ${time.format(context)}');
    _note(context, 'Asked. Your project lead will confirm.');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: data,
        builder: (context, _) => ListView(padding: const EdgeInsets.all(16), children: [
          for (final m in data.meetings)
            Card(
              child: ListTile(
                leading: const Icon(Icons.videocam_outlined),
                title: Text(m.$1, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(m.$2),
                trailing: m.$3 ? FilledButton(onPressed: () => _note(context, 'The call opens here in the real app'), child: const Text('Join')) : const StatusChip('Waiting'),
              ),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: () => _book(context), icon: const Icon(Icons.event_available), label: const Text('Ask for a meeting')),
        ]),
      );
}

class RenewalsPage extends StatelessWidget {
  const RenewalsPage({super.key});
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        for (final r in renewals) Card(child: ListTile(title: Text(r.$1, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text('${r.$2}\n${r.$3}'), isThreeLine: true)),
      ]);
}

class HelpPage extends StatelessWidget {
  final ClientData data;
  const HelpPage(this.data, {super.key});
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB83A2E)),
          onPressed: () {
            data.askChange('Urgent problem', 'Reported from the app', urgent: true);
            _note(context, 'Sent. Your team lead and the owner have been told.');
          },
          icon: const Icon(Icons.warning_amber_rounded),
          label: const Text('Report an urgent problem'),
        ),
        const SectionTitle('Videos and guides'),
        for (final g in const [('Welcome to your portal', 'Video · 2 min'), ('How to read your report', 'Video · 4 min'), ('Sending a voice or video request', 'Video · 1 min'), ('What each platform does', 'Guide · PDF')])
          Card(child: ListTile(leading: const Icon(Icons.play_circle_outline, color: brand), title: Text(g.$1), subtitle: Text(g.$2), onTap: () => _note(context, 'The video or guide is not made yet'))),
        const SectionTitle('Common questions'),
        for (final q in questions) Card(child: ExpansionTile(shape: const Border(), title: Text(q.$1), childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14), expandedAlignment: Alignment.centerLeft, children: [Text(q.$2)])),
      ]);
}

class RatePage extends StatefulWidget {
  const RatePage({super.key});
  @override
  State<RatePage> createState() => _RateState();
}

class _RateState extends State<RatePage> {
  int stars = 0;
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(20), children: [
        const Text('How are we doing?', textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 1; i <= 5; i++) IconButton(tooltip: '$i of 5', iconSize: 40, onPressed: () => setState(() => stars = i), icon: Icon(i <= stars ? Icons.star_rounded : Icons.star_outline_rounded, color: brand)),
        ]),
        const SizedBox(height: 12),
        const TextField(minLines: 3, maxLines: 6, decoration: InputDecoration(labelText: 'Anything we should know?')),
        const SizedBox(height: 14),
        FilledButton(onPressed: stars == 0 ? null : () { Navigator.pop(context); _note(context, 'Thank you. The owner will see this.'); }, child: const Text('Send')),
      ]);
}
