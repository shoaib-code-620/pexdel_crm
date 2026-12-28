// Pages behind the client's five tabs.
import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:intl/intl.dart';
import '../theme.dart' show Avatar, StatusChip;
import 'data.dart';
import 'kit.dart';

Widget _scroll(List<Widget> children) => ListView(padding: const EdgeInsets.all(16), children: children);

Widget watch(Widget Function(BuildContext) build) => ListenableBuilder(listenable: portal, builder: (context, _) => build(context));

Future<void> pickAndShare(BuildContext context) async {
  final f = await FilePicker.pickFile();
  if (f == null || !context.mounted) return;
  portal.addFile(f.name, 'From you · now');
  portal.say(Msg(true, 'Kept on this phone only', file: f.name));
  toast(context, 'Added. In this sample it is not uploaded.');
}

/// Reads the month out loud.
class AudioSummary extends StatefulWidget {
  final Widget Function(BuildContext, bool playing, VoidCallback toggle) builder;
  const AudioSummary({required this.builder, super.key});
  @override
  State<AudioSummary> createState() => _AudioState();
}

class _AudioState extends State<AudioSummary> {
  final voice = FlutterTts();
  bool playing = false;

  Future<void> _toggle() async {
    if (playing) {
      await voice.stop();
    } else {
      setState(() => playing = true);
      try {
        await voice.awaitSpeakCompletion(true);
        await voice.speak(monthSummary);
      } catch (_) {}
    }
    if (mounted) setState(() => playing = false);
  }

  @override
  void dispose() {
    if (playing) voice.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, playing, _toggle);
}

class ApprovalsPage extends StatefulWidget {
  const ApprovalsPage({super.key});
  @override
  State<ApprovalsPage> createState() => _ApprovalsState();
}

class _ApprovalsState extends State<ApprovalsPage> {
  Future<void> _change(Post p) async {
    final c = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('What should change?'),
        content: TextField(controller: c, autofocus: true, minLines: 2, maxLines: 5),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Send'))],
      ),
    );
    if (text != null && text.isNotEmpty) portal.answerPost(p, text);
  }

  @override
  Widget build(BuildContext context) => watch((context) {
        final next = portal.posts.where((p) => p.answer == null).firstOrNull;
        return _scroll([
          if (next != null) ...[
            Text('${portal.posts.length - portal.waitingPosts + 1} of ${portal.posts.length} · ${next.where} · ${next.date}', style: const TextStyle(color: muted)),
            Container(
              height: 300,
              margin: const EdgeInsets.symmetric(vertical: 10),
              padding: const EdgeInsets.all(22),
              alignment: Alignment.bottomLeft,
              decoration: BoxDecoration(color: Color(next.colour), borderRadius: BorderRadius.circular(22)),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(next.headline, style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800, height: 1.1)),
                const SizedBox(height: 8),
                Text(next.line, style: const TextStyle(color: Colors.white)),
              ]),
            ),
            Row(children: [
              Expanded(child: SoftButton('Ask for change', onTap: () => _change(next))),
              const SizedBox(width: 10),
              Expanded(child: FireButton('Approve', onTap: () => portal.answerPost(next, 'Approved'))),
            ]),
          ] else
            const Card(child: ListTile(leading: Icon(Icons.check_circle, color: flame), title: Text('All posts are answered'), subtitle: Text('Thank you. Your team has been told.'))),
          const Heading('January 2027 · first four weeks'),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            childAspectRatio: .8,
            children: [
              for (var day = 1; day <= 28; day++)
                Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: portal.posts.any((p) => p.day == day) ? softFlame : Colors.white, borderRadius: BorderRadius.circular(8)),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('$day', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    if (portal.posts.any((p) => p.day == day)) const Icon(Icons.circle, size: 7, color: flame),
                  ]),
                ),
            ],
          ),
          const Heading('All four'),
          for (final p in portal.posts) Card(child: ListTile(leading: CircleAvatar(backgroundColor: Color(p.colour)), title: Text(p.headline), subtitle: Text('${p.date} · ${p.where}'), trailing: StatusChip(p.answer == null ? 'Waiting' : p.answer == 'Approved' ? 'Approved' : 'Change sent'))),
        ]);
      });
}

class ReportPage extends StatelessWidget {
  final Report report;
  const ReportPage(this.report, {super.key});
  @override
  Widget build(BuildContext context) => _scroll([
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: Color(report.colour), borderRadius: BorderRadius.circular(22)),
          child: Text(report.headline, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
        ),
        for (final n in report.numbers) Card(child: ListTile(title: Text(n.$1), trailing: Text(n.$2, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)))),
        const Heading('In plain words'),
        Text(report.words),
      ]);
}

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});
  @override
  Widget build(BuildContext context) => watch((context) => _scroll([for (final a in portal.alerts) Card(child: ListTile(title: Text(a.$1, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(a.$2)))]));
}

class FilesPage extends StatelessWidget {
  const FilesPage({super.key});
  @override
  Widget build(BuildContext context) => watch((context) => _scroll([
        for (final f in portal.files) Card(child: ListTile(leading: const Icon(Icons.description_outlined), title: Text(f.$1), subtitle: Text(f.$2), onTap: () => toast(context, 'Sample only: there is no file to open'))),
        const SizedBox(height: 10),
        FireButton('Upload a photo or file', icon: Icons.upload_file, onTap: () => pickAndShare(context)),
      ]));
}

class RequestsPage extends StatelessWidget {
  const RequestsPage({super.key});

  Future<void> _answer(BuildContext context, Request r) async {
    final c = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(r.question!),
        content: TextField(controller: c, autofocus: true),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Send'))],
      ),
    );
    if (text != null && text.isNotEmpty) portal.answerQuestion(r, text);
  }

  @override
  Widget build(BuildContext context) => watch((context) => _scroll([
        for (final r in portal.requests)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(r.question ?? r.note, style: const TextStyle(color: muted, fontSize: 13)),
                const SizedBox(height: 10),
                Stages(stagesOfRequest, r.stage),
                if (r.question != null) Padding(padding: const EdgeInsets.only(top: 10), child: SizedBox(width: double.infinity, child: FilledButton(onPressed: () => _answer(context, r), child: const Text('Answer')))),
                if (r.stage == 3)
                  Row(children: [
                    for (var i = 1; i <= 5; i++)
                      IconButton(tooltip: '$i of 5', visualDensity: VisualDensity.compact, onPressed: () => portal.changed(() => r.stars = i), icon: Icon(i <= r.stars ? Icons.star_rounded : Icons.star_outline_rounded, color: flame)),
                  ]),
              ]),
            ),
          ),
      ]));
}

/// What a call looks like. No call is connected in the sample.
class CallScreen extends StatefulWidget {
  final bool video;
  const CallScreen({this.video = false, super.key});
  @override
  State<CallScreen> createState() => _CallState();
}

class _CallState extends State<CallScreen> {
  int seconds = 0;
  final on = <String>{};
  late final Timer timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => seconds++));

  @override
  void initState() {
    super.initState();
    if (widget.video) on.add('Video');
    timer.isActive;
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: night),
          child: SafeArea(
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white),
              child: Column(children: [
                const Spacer(),
                Avatar(portal.manager, size: 110),
                const SizedBox(height: 18),
                Text(portal.manager, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                Text('Account manager · ${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}'),
                const SizedBox(height: 16),
                const Wave(),
                const Padding(padding: EdgeInsets.all(12), child: Text('Sample call: nobody is connected', style: TextStyle(fontSize: 12, color: Colors.white60))),
                const Spacer(),
                Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
                  for (final b in const ['Mute', 'Speaker', 'Video', 'Share', 'Chat', 'Record'])
                    ChoiceChip(label: SizedBox(width: 62, child: Text(b, textAlign: TextAlign.center)), selected: on.contains(b), showCheckmark: false, backgroundColor: Colors.white12, selectedColor: flame, labelStyle: const TextStyle(color: Colors.white), onSelected: (v) => setState(() => v ? on.add(b) : on.remove(b))),
                ]),
                const SizedBox(height: 22),
                FilledButton(style: FilledButton.styleFrom(backgroundColor: const Color(0xFFC62828), minimumSize: const Size(160, 52)), onPressed: () => Navigator.pop(context), child: const Text('End call')),
                const SizedBox(height: 22),
              ]),
            ),
          ),
        ),
      );
}

class MeetingsPage extends StatelessWidget {
  const MeetingsPage({super.key});

  Future<void> _book(BuildContext context) async {
    final now = DateTime.now();
    final day = await showDatePicker(context: context, initialDate: now, firstDate: now, lastDate: now.add(const Duration(days: 90)));
    if (day == null || !context.mounted) return;
    final time = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 19, minute: 0));
    if (time == null || !context.mounted) return;
    portal.askMeeting('${DateFormat('d MMM').format(day)} at ${time.format(context)}');
    toast(context, 'Asked. Your account manager will confirm.');
  }

  @override
  Widget build(BuildContext context) => watch((context) => _scroll([
        for (final m in portal.meetings)
          Card(
            child: ListTile(
              leading: const Icon(Icons.videocam_outlined),
              title: Text(m.$1, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(m.$2),
              trailing: m.$3 ? FilledButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CallScreen(video: true))), child: const Text('Join')) : const StatusChip('Waiting'),
            ),
          ),
        const SizedBox(height: 10),
        FireButton('Pick a time', icon: Icons.event_available, onTap: () => _book(context)),
      ]));
}

class PaymentsPage extends StatelessWidget {
  const PaymentsPage({super.key});
  @override
  Widget build(BuildContext context) => _scroll([
        const Hero1(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('TO PAY'), Text('\$600', style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800)), Text('Due 30 Dec · Website, second stage')])),
        for (final i in invoices)
          Card(
            child: ListTile(
              title: Text('${i.$2} · ${i.$3}', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${i.$1} · ${i.$4}'),
              trailing: StatusChip(i.$5),
            ),
          ),
        const Padding(padding: EdgeInsets.all(8), child: Text('No payment is taken in the app.', style: TextStyle(color: muted))),
      ]);
}

class BusinessPage extends StatelessWidget {
  const BusinessPage({super.key});
  @override
  Widget build(BuildContext context) => _scroll([
        const Heading('Business details'),
        for (final d in const [('Business name', 'Northside Dental'), ('Website', 'northsidedental.example'), ('Account manager', 'Sara'), ('Active since', 'March 2026'), ('Industry', 'Healthcare · Dental clinic · Local business')])
          Card(child: ListTile(title: Text(d.$1, style: const TextStyle(color: muted, fontSize: 13)), subtitle: Text(d.$2, style: const TextStyle(color: navy, fontSize: 16, fontWeight: FontWeight.w700)))),
        const Heading('Services you have'),
        for (final s in const ['SEO and Google Business Profile', 'Social media and Google Ads', 'Website care']) Card(child: ListTile(title: Text(s), trailing: const Text('Monthly'))),
        const Heading('Website and renewals'),
        for (final r in renewals) Card(child: ListTile(title: Text(r.$1, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text('${r.$2}\n${r.$3}'), isThreeLine: true)),
      ]);
}

class HelpPage extends StatelessWidget {
  const HelpPage({super.key});
  @override
  Widget build(BuildContext context) => _scroll([
        FireButton('Send an urgent request', icon: Icons.warning_amber_rounded, onTap: () {
          portal.addRequest('Urgent problem, please call me', urgent: true);
          toast(context, 'Sent. Your account manager and the owner are told first.');
        }),
        const Heading('Videos and guides'),
        for (final g in const [('Welcome to your portal', 'Video · 2 min'), ('How to read your report', 'Video · 4 min'), ('Sending a voice or video request', 'Video · 1 min'), ('What each platform does', 'Guide · PDF')])
          Card(child: ListTile(leading: const Icon(Icons.play_circle_outline, color: flame), title: Text(g.$1), subtitle: Text(g.$2), onTap: () => toast(context, 'The video or guide is not made yet'))),
        const Heading('Common questions'),
        for (final q in faqs) Card(child: ExpansionTile(shape: const Border(), title: Text(q.$1), childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14), expandedAlignment: Alignment.centerLeft, children: [Text(q.$2)])),
      ]);
}
