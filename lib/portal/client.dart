// The client's side of the app: its own sign-in and its own screens, as in the approved mockup.
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../agent_orb.dart';
import '../theme.dart' show Avatar;
import 'data.dart';
import 'kit.dart';
import 'pages.dart';

class ClientSignIn extends StatefulWidget {
  const ClientSignIn({super.key});
  @override
  State<ClientSignIn> createState() => _SignInState();
}

class _SignInState extends State<ClientSignIn> {
  // filled in with the sample login until real client accounts exist
  final email = TextEditingController(text: demoClientEmail), password = TextEditingController(text: demoClientPassword);
  String? error;

  void _go() {
    if (!isDemoClient(email.text, password.text)) return setState(() => error = 'That email or password is not right.');
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const ClientPortal()));
  }

  @override
  Widget build(BuildContext context) => Theme(
        data: portalTheme(),
        child: Container(
          decoration: ground,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(),
            body: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Image.asset('assets/logo.png', height: 100),
                      const SizedBox(height: 14),
                      const Text('Client Reporting Portal', textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      const Text('Your reports, progress and support in one place.', textAlign: TextAlign.center, style: TextStyle(color: muted)),
                      const SizedBox(height: 20),
                      TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
                      const SizedBox(height: 10),
                      TextField(controller: password, obscureText: true, onSubmitted: (_) => _go(), decoration: const InputDecoration(labelText: 'Password')),
                      if (error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(error!, style: const TextStyle(color: ember))),
                      const SizedBox(height: 16),
                      FireButton('Sign in', onTap: _go),
                      TextButton(onPressed: () => toast(context, 'Your account manager can reset it for you'), child: const Text('Forgot password?', style: TextStyle(color: flame))),
                      const Center(child: SampleTag()),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

const _tabs = ['Home', 'Results', 'Talk', 'Reports', 'Chat'];

class ClientPortal extends StatefulWidget {
  const ClientPortal({super.key});
  @override
  State<ClientPortal> createState() => _PortalState();
}

class _PortalState extends State<ClientPortal> with HidesOrb {
  int tab = 0;
  final input = TextEditingController();

  // the Talk button
  final speech = SpeechToText();
  final said = TextEditingController();
  bool listening = false;
  String language = 'en';

  @override
  void dispose() {
    speech.cancel();
    input.dispose();
    said.dispose();
    super.dispose();
  }

  void _page(String title, Widget body) => openPortalPage(context, title, body);
  void _go(int t) => setState(() => tab = t);

  Future<void> _holdStart() async {
    if (!await speech.initialize()) {
      if (mounted) toast(context, 'Voice is not available. Allow the microphone, or type.');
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

  Future<void> _holdEnd() async {
    await speech.stop();
    if (mounted) setState(() => listening = false);
  }

  Widget _title(String text, {List<Widget> actions = const []}) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 8, 0, 8),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -.5))),
          ...actions,
        ]),
      );

  Widget _list(List<Widget> children) => ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: children);

  Widget _need(String tag, Color tone, String title, String note, String button, VoidCallback onTap) => Card(
        color: tone,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tag, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1, color: flame)),
            Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            Text(note, style: const TextStyle(color: muted)),
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: onTap, child: Text(button))),
          ]),
        ),
      );

  Widget _platform(String name, String value, String note, List<num> line, Color colour, int report) => Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _page(reports[report].name, ReportPage(reports[report])),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [Icon(Icons.square_rounded, size: 10, color: colour), const SizedBox(width: 5), Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)))]),
              Text(value, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
              Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 12)),
              Spark(line, colour),
            ]),
          ),
        ),
      );

  Widget _home() {
    final q = portal.question;
    return _list([
      _title('Hi, ${portal.business.split(' ').first}', actions: [
        IconButton(tooltip: 'Notifications', onPressed: () => _page('Notifications', const NotificationsPage()), icon: Badge(label: Text('${portal.alerts.length}'), child: const Icon(Icons.notifications_none_rounded))),
        IconButton(tooltip: 'Menu', onPressed: () => _menu(), icon: Avatar(portal.business, size: 36)),
      ]),
      Hero1(
        child: Column(children: [
          SizedBox(
            width: 120,
            height: 120,
            child: Stack(alignment: Alignment.center, children: [
              const SizedBox.expand(child: CircularProgressIndicator(value: .82, strokeWidth: 10, color: Color(0xFFFF8A4C), backgroundColor: Colors.white24)),
              const Column(mainAxisSize: MainAxisSize.min, children: [Text('82', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, height: 1)), Text('out of 100', style: TextStyle(fontSize: 11))]),
            ]),
          ),
          const SizedBox(height: 12),
          const Text('Your business is growing.', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const Text('96 people contacted you this month, 7 more than last month. Most found you on Google.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 12),
          AudioSummary(builder: (_, playing, toggle) => OutlinedButton.icon(style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white38)), onPressed: toggle, icon: Icon(playing ? Icons.stop : Icons.play_arrow), label: Text(playing ? 'Stop' : 'Hear my month · 1 min'))),
        ]),
      ),
      const Heading('Needs you'),
      if (portal.waitingPosts > 0) _need('APPROVE', softFlame, '${portal.waitingPosts} posts for January', 'Takes about one minute', 'Review posts', () => _page('Approve posts', const ApprovalsPage())),
      if (q != null) _need('REPLY', lilac, q.title, 'Your team asked one question', 'Answer now', () => _page('My requests', const RequestsPage())),
      _need('READ', mint, 'November report is ready', '3 wins and 1 thing to fix', 'Open my month', () => _go(3)),
      const Heading('Your platforms'),
      IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: _platform('Google profile', '5,210', 'profile views', const [3900, 4100, 4100, 4500, 4900, 5210], const Color(0xFF1A73E8), 1)),
        Expanded(child: _platform('SEO', '24', 'keywords on page 1', const [12, 14, 14, 17, 21, 24], const Color(0xFF0B8457), 0)),
      ])),
      IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: _platform('Social media', '12.4k', 'people reached', const [9, 8, 10, 10, 11, 12], const Color(0xFFC2185B), 2)),
        Expanded(child: _platform('Google Ads', '\$18', 'cost per lead', const [23, 22, 22, 21, 20, 18], const Color(0xFFB45309), 3)),
      ])),
      const Heading('What we are doing this month'),
      const Card(child: Padding(padding: EdgeInsets.all(12), child: Stages(['Plan', 'Content', 'Your OK', 'Publish', 'Report'], 2))),
    ]);
  }

  void _menu() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (sheet) => Theme(
          data: portalTheme(),
          child: SafeArea(
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final m in <(IconData, String, Widget)>[
                  (Icons.event_available_outlined, 'Approvals and calendar', const ApprovalsPage()),
                  (Icons.storefront_outlined, 'My business', const BusinessPage()),
                  (Icons.videocam_outlined, 'Meetings', const MeetingsPage()),
                  (Icons.receipt_long_outlined, 'Payments', const PaymentsPage()),
                  (Icons.folder_outlined, 'Shared files', const FilesPage()),
                  (Icons.help_outline, 'Help and guides', const HelpPage()),
                ])
                  ListTile(leading: Icon(m.$1), title: Text(m.$2), onTap: () { Navigator.pop(sheet); _page(m.$2, m.$3); }),
                ListTile(leading: const Icon(Icons.logout), title: const Text('Sign out'), onTap: () { Navigator.pop(sheet); Navigator.pop(context); }),
              ]),
            ),
          ),
        ),
      );

  Widget _results() => _list([
        _title('My results'),
        Hero1(
          child: Column(children: [
            const Text('96', style: TextStyle(fontSize: 46, fontWeight: FontWeight.w800, height: 1)),
            const Text('contacts in November'),
            const SizedBox(height: 8),
            const Spark(contacts, Color(0xFFFF9D63), height: 60),
            Row(children: [for (var i = 0; i < monthShort.length; i++) Expanded(child: Text('${monthShort[i]}\n${contacts[i]}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Colors.white70)))]),
          ]),
        ),
        const Heading('From seen to contacted'),
        for (final f in const [('8,690', 'saw your business', 1.0, violet), ('3,480', 'visited your website', .8, Color(0xFF6B2D7C)), ('96', 'called or wrote to you', .6, Color(0xFFC2410C))])
          FractionallySizedBox(
            widthFactor: f.$3,
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 3),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: f.$4, borderRadius: BorderRadius.circular(12)),
              child: Text('${f.$1}\n${f.$2}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ),
        const Heading('New leads'),
        for (final l in portal.leads)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.about, style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(l.how, style: const TextStyle(color: muted, fontSize: 13)),
                const SizedBox(height: 8),
                SizedBox(width: double.infinity, child: SoftButton(l.done ? 'Marked done ✓' : l.action, onTap: l.done ? null : () => portal.changed(() => l.done = true))),
              ]),
            ),
          ),
        const Heading('Latest reviews · 4.8 ★★★★★'),
        const Card(child: ListTile(title: Text('“Very friendly staff.”'), subtitle: Text('5 stars'))),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('“Had to wait a bit.”', style: TextStyle(fontWeight: FontWeight.w700)),
              const Text('3 stars', style: TextStyle(color: muted, fontSize: 13)),
              const SizedBox(height: 8),
              if (portal.reviewReply == null)
                SoftButton('See suggested reply', onTap: () async {
                  const reply = 'Thank you for telling us, and sorry for the wait. We are adding more time between appointments.';
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (d) => AlertDialog(
                      title: const Text('Suggested reply'),
                      content: const Text(reply),
                      actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Not now')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Use it'))],
                    ),
                  );
                  if (ok == true) portal.changed(() => portal.reviewReply = reply);
                })
              else
                Text('Your reply: ${portal.reviewReply}'),
            ]),
          ),
        ),
      ]);

  Widget _talk() => _list([
        _title('Tell us'),
        Hero1(
          child: Column(children: [
            const SizedBox(height: 10),
            Text(listening ? 'Listening…' : 'Hold the button and speak', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            const Wave(),
            const SizedBox(height: 18),
            GestureDetector(
              onTapDown: (_) => _holdStart(),
              onTapUp: (_) => _holdEnd(),
              onLongPressEnd: (_) => _holdEnd(),
              child: Semantics(
                button: true,
                label: 'Hold to speak',
                child: Container(width: 110, height: 110, decoration: BoxDecoration(color: listening ? ember : flame, shape: BoxShape.circle, border: Border.all(color: Colors.white24, width: 10)), child: const Icon(Icons.mic, color: Colors.white, size: 40)),
              ),
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              style: SegmentedButton.styleFrom(foregroundColor: Colors.white, selectedForegroundColor: navy, selectedBackgroundColor: Colors.white),
              segments: const [ButtonSegment(value: 'en', label: Text('English')), ButtonSegment(value: 'ur', label: Text('اردو'))],
              selected: {language},
              onSelectionChanged: (v) => setState(() => language = v.first),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        TextField(controller: said, minLines: 2, maxLines: 5, onChanged: (_) => setState(() {}), decoration: const InputDecoration(hintText: 'Your words appear here. You can also type.')),
        const SizedBox(height: 10),
        FireButton('Send to my team', icon: Icons.send_rounded, onTap: said.text.trim().isEmpty ? null : () {
          portal.addRequest(said.text.trim());
          said.clear();
          toast(context, 'Sent. You can follow it in My requests.');
          _go(4);
        }),
        const SizedBox(height: 8),
        SoftButton('Add a photo, video or file', onTap: () => pickAndShare(context)),
      ]);

  Widget _reports() => _list([
        _title('Reports'),
        Hero1(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('YOUR MONTH IN 30 SECONDS · NOVEMBER 2026', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFFFFB08A))),
            for (final c in const [('Biggest win', 'Calls and leads up to 96'), ('To improve', 'Social replies are slow'), ('Next month', 'Teeth whitening campaign')])
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(12)),
                child: Text.rich(TextSpan(children: [TextSpan(text: '${c.$1}\n', style: const TextStyle(fontSize: 12, color: Color(0xFFFFB08A))), TextSpan(text: c.$2, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))])),
              ),
            const SizedBox(height: 12),
            AudioSummary(builder: (_, playing, toggle) => Row(children: [
                  IconButton.filled(tooltip: playing ? 'Stop' : 'Play audio summary', style: IconButton.styleFrom(backgroundColor: Colors.white, foregroundColor: navy), onPressed: toggle, icon: Icon(playing ? Icons.stop : Icons.play_arrow)),
                  const SizedBox(width: 8),
                  const Flexible(child: FittedBox(child: Wave())),
                ])),
          ]),
        ),
        const Heading('Report for each platform'),
        for (final r in portal.shownReports)
          Card(
            color: Color(r.colour),
            child: ListTile(
              title: Text(r.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              subtitle: Text(r.headline, style: const TextStyle(color: Colors.white70)),
              trailing: const Icon(Icons.arrow_forward, color: Colors.white),
              onTap: () => _page(r.name, ReportPage(r)),
            ),
          ),
        const Heading('Earlier months'),
        Wrap(spacing: 8, children: [for (final m in const ['July', 'August', 'September', 'October']) ActionChip(label: Text(m), onPressed: () => toast(context, 'Only November has sample figures'))]),
      ]);

  Widget _chat() => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(children: [
            Row(children: [
              Avatar(portal.manager, size: 40),
              const SizedBox(width: 10),
              Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: '${portal.manager}\n', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)), const TextSpan(text: 'Account manager · online', style: TextStyle(color: Color(0xFF0B8457), fontSize: 12))]))),
              IconButton.filled(tooltip: 'Voice call', style: IconButton.styleFrom(backgroundColor: const Color(0xFF0B6E4F)), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CallScreen())), icon: const Icon(Icons.call, color: Colors.white)),
              IconButton.filled(tooltip: 'Video call', style: IconButton.styleFrom(backgroundColor: const Color(0xFF1656B0)), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CallScreen(video: true))), icon: const Icon(Icons.videocam, color: Colors.white)),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: SoftButton('My requests', onTap: () => _page('My requests', const RequestsPage()))),
              const SizedBox(width: 8),
              Expanded(child: SoftButton('Files', onTap: () => _page('Shared files', const FilesPage()))),
            ]),
          ]),
        ),
        Expanded(
          child: ListView(reverse: true, padding: const EdgeInsets.all(16), children: [
            for (final m in portal.messages.reversed)
              Align(
                alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 290),
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: m.mine ? violet : Colors.white, borderRadius: BorderRadius.circular(16)),
                  child: DefaultTextStyle.merge(
                    style: TextStyle(color: m.mine ? Colors.white : navy),
                    child: m.voiceSeconds != null
                        ? Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.play_arrow, color: Colors.white), const Flexible(child: FittedBox(child: Wave())), Text('  0:${m.voiceSeconds}')])
                        : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                            if (m.file != null) Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.description, color: flame, size: 18), const SizedBox(width: 6), Flexible(child: Text(m.file!, style: const TextStyle(fontWeight: FontWeight.w800)))]),
                            Text(m.text),
                          ]),
                  ),
                ),
              ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
          child: Row(children: [
            IconButton(tooltip: 'Add a file', onPressed: () => pickAndShare(context), icon: const Icon(Icons.add)),
            Expanded(child: TextField(controller: input, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'Write a message'))),
            IconButton(tooltip: 'Voice note', onPressed: () => _go(2), icon: const Icon(Icons.mic_none)),
            IconButton.filled(
              tooltip: 'Send',
              style: IconButton.styleFrom(backgroundColor: flame),
              onPressed: () {
                if (input.text.trim().isEmpty) return;
                portal.say(Msg(true, input.text.trim()));
                input.clear();
              },
              icon: const Icon(Icons.send_rounded, color: Colors.white),
            ),
          ]),
        ),
      ]);

  Widget _nav() => SafeArea(
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
          child: Row(children: [
            for (var i = 0; i < _tabs.length; i++)
              Expanded(
                child: InkWell(
                  onTap: () => _go(i),
                  child: i == 2
                      ? Center(heightFactor: 1, child: Container(width: 48, height: 48, alignment: Alignment.center, decoration: const BoxDecoration(color: flame, shape: BoxShape.circle), child: Text(_tabs[i], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13))))
                      : Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Text(_tabs[i], textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: tab == i ? flame : muted))),
                ),
              ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Theme(
        data: portalTheme(),
        child: watch((context) => Container(
              decoration: ground,
              child: Scaffold(
                backgroundColor: Colors.transparent,
                body: SafeArea(
                  bottom: false,
                  child: Column(children: [
                    const Padding(padding: EdgeInsets.only(top: 4), child: SampleTag()),
                    Expanded(child: [_home, _results, _talk, _reports, _chat][tab]()),
                  ]),
                ),
                bottomNavigationBar: MediaQuery.of(context).viewInsets.bottom > 0 ? null : _nav(),
              ),
            )),
      );
}
