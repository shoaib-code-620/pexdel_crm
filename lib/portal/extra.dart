// What the approved mockup has that the first client screens did not: reports, post approvals and calendar,
// voice notes, calls and business details. Same look as the rest of the app. All sample data.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../theme.dart';
import 'data.dart';
import 'more.dart';

/// Reads the month out loud.
class AudioSummary extends StatefulWidget {
  const AudioSummary({super.key});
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
  Widget build(BuildContext context) => OutlinedButton.icon(onPressed: _toggle, icon: Icon(playing ? Icons.stop : Icons.play_arrow), label: Text(playing ? 'Stop' : 'Hear my month · 1 min'));
}

/// Health score out of 100.
class ScoreTile extends StatelessWidget {
  const ScoreTile({super.key});
  @override
  Widget build(BuildContext context) => const Tile(
        color: butter,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            SizedBox(
              width: 72,
              height: 72,
              child: Stack(alignment: Alignment.center, children: [
                SizedBox.expand(child: CircularProgressIndicator(value: .82, strokeWidth: 8, color: brand, backgroundColor: Colors.white)),
                Text('82', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
              ]),
            ),
            SizedBox(width: 14),
            Expanded(child: Text('Your business is growing. 96 people contacted you this month, 7 more than last month.', style: TextStyle(fontWeight: FontWeight.w700))),
          ]),
          SizedBox(height: 10),
          AudioSummary(),
        ]),
      );
}

class ReportsPage extends StatelessWidget {
  final ClientData data;
  const ReportsPage(this.data, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: data,
        builder: (context, _) => ListView(padding: const EdgeInsets.all(16), children: [
          const SectionTitle('November in 30 seconds'),
          for (final c in const [('Biggest win', 'Calls and leads up to 96'), ('To improve', 'Social replies are slow'), ('Next month', 'Teeth whitening campaign')])
            Card(child: ListTile(title: Text(c.$1, style: const TextStyle(fontSize: 12, color: Colors.black54)), subtitle: Text(c.$2, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ink)))),
          const AudioSummary(),
          const SectionTitle('Report for each platform'),
          for (final r in data.shownReports)
            Card(child: ListTile(title: Text(r.name, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(r.headline), trailing: const Icon(Icons.chevron_right), onTap: () => openPage(context, r.name, _Report(r)))),
          const SectionTitle('Earlier months'),
          Wrap(spacing: 8, children: [for (final m in const ['July', 'August', 'September', 'October']) ActionChip(label: Text(m), onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Only November has sample figures'))))]),
        ]),
      );
}

class _Report extends StatelessWidget {
  final Report r;
  const _Report(this.r);
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        Text(r.headline, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        for (final n in r.numbers) Card(child: ListTile(title: Text(n.$1), trailing: Text(n.$2, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)))),
        const SectionTitle('In plain words'),
        Text(r.words),
      ]);
}

Future<String?> askLine(BuildContext context, String title) {
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: TextField(controller: c, autofocus: true, minLines: 1, maxLines: 5),
      actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Send'))],
    ),
  );
}

class ApprovalsPage extends StatelessWidget {
  final ClientData data;
  const ApprovalsPage(this.data, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: data,
        builder: (context, _) {
          final next = data.posts.where((p) => p.answer == null).firstOrNull;
          return ListView(padding: const EdgeInsets.all(16), children: [
            if (next != null) ...[
              Text('${data.posts.length - data.waitingPosts + 1} of ${data.posts.length} · ${next.where} · ${next.date}', style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 8),
              Tile(
                color: blush,
                child: SizedBox(
                  height: 180,
                  width: double.infinity,
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(next.headline, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, height: 1.1)),
                    const SizedBox(height: 6),
                    Text(next.line),
                  ]),
                ),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: () async {
                  final text = await askLine(context, 'What should change?');
                  if (text != null && text.isNotEmpty) data.answerPost(next, text);
                }, child: const Text('Ask for change'))),
                const SizedBox(width: 10),
                Expanded(child: FilledButton(onPressed: () => data.answerPost(next, 'Approved'), child: const Text('Approve'))),
              ]),
            ] else
              const Card(child: ListTile(leading: Icon(Icons.check_circle, color: brand), title: Text('All posts are answered'), subtitle: Text('Your team has been told.'))),
            const SectionTitle('January 2027 · first four weeks'),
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
                    decoration: BoxDecoration(color: data.posts.any((p) => p.day == day) ? butter : card, borderRadius: BorderRadius.circular(8), border: Border.all(color: hair)),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text('$day', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      if (data.posts.any((p) => p.day == day)) const Icon(Icons.circle, size: 7, color: brand),
                    ]),
                  ),
              ],
            ),
            const SectionTitle('All posts'),
            for (final p in data.posts) Card(child: ListTile(title: Text(p.headline), subtitle: Text('${p.date} · ${p.where}'), trailing: StatusChip(p.answer == null ? 'Waiting' : p.answer == 'Approved' ? 'Approved' : 'Change sent'))),
          ]);
        },
      );
}

/// Hold the button and speak; the words go to the team as a change request.
class TellUsPage extends StatefulWidget {
  final ClientData data;
  const TellUsPage(this.data, {super.key});
  @override
  State<TellUsPage> createState() => _TellUsState();
}

class _TellUsState extends State<TellUsPage> {
  final speech = SpeechToText();
  final said = TextEditingController();
  bool listening = false;
  String language = 'en';

  @override
  void dispose() {
    speech.cancel();
    said.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await speech.initialize()) {
      messenger.showSnackBar(const SnackBar(content: Text('Voice is not available. Allow the microphone, or type.')));
      return;
    }
    speech.statusListener = (s) {
      if (s == 'done' && mounted) setState(() => listening = false);
    };
    speech.errorListener = (_) {
      if (mounted) setState(() => listening = false);
    };
    String? locale;
    for (final l in await speech.locales()) {
      if (l.localeId.toLowerCase().startsWith(language)) {
        locale = l.localeId;
        break;
      }
    }
    if (!mounted) return;
    final before = said.text.trim();
    setState(() => listening = true);
    await speech.listen(
      onResult: (r) {
        if (mounted) setState(() => said.text = [before, r.recognizedWords].where((s) => s.isNotEmpty).join(' '));
      },
      listenOptions: SpeechListenOptions(localeId: locale, listenMode: ListenMode.dictation, partialResults: true, listenFor: const Duration(minutes: 1), pauseFor: const Duration(seconds: 20)),
    );
  }

  Future<void> _stop() async {
    await speech.stop();
    if (mounted) setState(() => listening = false);
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        Text(listening ? 'Listening…' : 'Hold the button and speak', textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        Center(
          child: GestureDetector(
            onTapDown: (_) => _start(),
            onTapUp: (_) => _stop(),
            onLongPressEnd: (_) => _stop(),
            child: Semantics(
              button: true,
              label: 'Hold to speak',
              child: Container(width: 100, height: 100, decoration: BoxDecoration(color: listening ? ink : brand, shape: BoxShape.circle), child: const Icon(Icons.mic, color: Colors.white, size: 40)),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'en', label: Text('English')), ButtonSegment(value: 'ur', label: Text('اردو'))],
            selected: {language},
            onSelectionChanged: (v) => setState(() => language = v.first),
          ),
        ),
        const SizedBox(height: 12),
        TextField(controller: said, minLines: 3, maxLines: 6, onChanged: (_) => setState(() {}), decoration: const InputDecoration(hintText: 'Your words appear here. You can also type.')),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: said.text.trim().isEmpty ? null : () {
            widget.data.askChange(said.text.trim(), 'Sent by voice note');
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sent. Follow it under Changes.')));
            Navigator.pop(context);
          },
          icon: const Icon(Icons.send_rounded),
          label: const Text('Send to my team'),
        ),
      ]);
}

/// What a call with the account manager looks like. No call is connected in the sample.
class CallScreen extends StatefulWidget {
  final String name;
  final bool video;
  const CallScreen(this.name, {this.video = false, super.key});
  @override
  State<CallScreen> createState() => _CallState();
}

class _CallState extends State<CallScreen> {
  int seconds = 0;
  late final Set<String> on = {if (widget.video) 'Video'};
  Timer? timer;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => seconds++));
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: ink,
        body: SafeArea(
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Colors.white),
            child: Column(children: [
              const Spacer(),
              Avatar(widget.name, size: 100),
              const SizedBox(height: 16),
              Text(widget.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
              Text('${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}'),
              const Padding(padding: EdgeInsets.all(12), child: Text('Sample call: nobody is connected', style: TextStyle(fontSize: 12, color: Colors.white60))),
              const Spacer(),
              Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
                for (final b in const ['Mute', 'Speaker', 'Video', 'Share'])
                  FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(0, 44), backgroundColor: on.contains(b) ? brand : Colors.white12, foregroundColor: Colors.white), onPressed: () => setState(() => on.contains(b) ? on.remove(b) : on.add(b)), child: Text(b)),
              ]),
              const SizedBox(height: 20),
              FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red, minimumSize: const Size(160, 50)), onPressed: () => Navigator.pop(context), child: const Text('End call')),
              const SizedBox(height: 22),
            ]),
          ),
        ),
      );
}

class BusinessPage extends StatelessWidget {
  final ClientData data;
  const BusinessPage(this.data, {super.key});
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        const SectionTitle('Business details'),
        for (final d in [('Business name', data.company), ('Website', 'brightlinedental.example'), ('Account manager', data.team.first.$1), ('Active since', 'March 2026'), ('Industry', 'Healthcare · Dental clinic · Local business')])
          Card(child: ListTile(title: Text(d.$1, style: const TextStyle(color: Colors.black54, fontSize: 13)), subtitle: Text(d.$2, style: const TextStyle(color: ink, fontSize: 16, fontWeight: FontWeight.w700)))),
        const SectionTitle('Services you have'),
        for (final s in const ['SEO and Google Business Profile', 'Social media and Google Ads', 'Website care']) Card(child: ListTile(title: Text(s), trailing: const Text('Monthly'))),
      ]);
}
