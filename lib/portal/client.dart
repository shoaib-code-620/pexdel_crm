// What a client would see: their project, its progress, changes they ask for and messages with the team.
import 'package:flutter/material.dart';
import '../agent_orb.dart';
import '../theme.dart';
import 'data.dart';
import 'extra.dart';
import 'more.dart';
import 'more_data.dart';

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
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Image.asset('assets/logo.png', height: 130),
                const SizedBox(height: 24),
                const Text('Your project, in your pocket', textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                const Text('Sign in with the login we sent you.', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
                const SizedBox(height: 24),
                TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
                const SizedBox(height: 10),
                TextField(controller: password, obscureText: true, onSubmitted: (_) => _go(), decoration: const InputDecoration(labelText: 'Password')),
                if (error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(error!, style: const TextStyle(color: Colors.red))),
                const SizedBox(height: 18),
                FilledButton(onPressed: _go, child: const Text('Sign in')),
                const SizedBox(height: 10),
                const Text('Sample data: nothing is saved or sent.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.black45)),
              ]),
            ),
          ),
        ),
      );
}

/// The client's home, signed in.
class ClientPortal extends StatelessWidget {
  const ClientPortal({super.key});
  @override
  Widget build(BuildContext context) => ClientHome(portal, onSignOut: () => Navigator.of(context).pop());
}

class ClientHome extends StatefulWidget {
  final ClientData data;
  final VoidCallback onSignOut;
  const ClientHome(this.data, {required this.onSignOut, super.key});
  @override
  State<ClientHome> createState() => _ClientHomeState();
}

class _ClientHomeState extends State<ClientHome> with HidesOrb {
  int tab = 0;
  String filter = 'All';
  final input = TextEditingController();

  ClientData get d => widget.data;

  void _openWork(Work w) => Navigator.push(context, MaterialPageRoute(builder: (_) => WorkScreen(d, w)));

  void _page(String title, Widget body) => openPage(context, title, body);

  Widget _head(String title, {List<Widget> actions = const []}) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 14, 0, 8),
        child: Row(children: [Expanded(child: Text(title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -.6))), ...actions]),
      );

  Widget _list(List<Widget> children) => ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 170), children: children);

  Widget _workCard(Work w) => Card(
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
          title: Text(w.title, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Padding(padding: const EdgeInsets.only(top: 6), child: Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [StatusChip(w.status), Text('${w.owner} · due ${w.due}')])),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _openWork(w),
        ),
      );

  Widget _home() {
    final waiting = d.work.where((w) => w.status == 'Waiting for you').toList();
    final asked = d.messages.where((m) => m.asks != null && !m.answered).toList();
    return _list([
      _head('Hello, ${d.client.split(' ').first}', actions: [
        IconButton(tooltip: 'Notifications', onPressed: () => _page('Notifications', _alerts()), icon: Badge(label: Text('${d.alerts.length}'), child: const Icon(Icons.notifications_none_rounded))),
        IconButton(tooltip: 'My profile', onPressed: () => _page('My profile', _profile()), icon: Avatar(d.client, size: 36)),
      ]),
      Tile(
        color: ink,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(d.company.toUpperCase(), style: const TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.4)),
          const SizedBox(height: 4),
          Text(d.project, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${d.progress}%', style: const TextStyle(color: brand, fontSize: 40, fontWeight: FontWeight.w800, height: 1)),
            const SizedBox(width: 8),
            const Padding(padding: EdgeInsets.only(bottom: 4), child: Text('done', style: TextStyle(color: Colors.white70))),
          ]),
          const SizedBox(height: 10),
          ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: d.progress / 100, minHeight: 9, color: brand, backgroundColor: Colors.white12)),
          const SizedBox(height: 14),
          Row(children: [
            for (var i = 0; i < d.stages.length; i++)
              Expanded(
                child: Column(children: [
                  Icon(i < d.stage ? Icons.check_circle : i == d.stage ? Icons.radio_button_checked : Icons.circle_outlined, size: 18, color: i <= d.stage ? brand : Colors.white38),
                  const SizedBox(height: 4),
                  Text(d.stages[i], style: TextStyle(fontSize: 11, color: i <= d.stage ? Colors.white : Colors.white38)),
                ]),
              ),
          ]),
        ]),
      ),
      const SizedBox(height: 12),
      const ScoreTile(),
      const SizedBox(height: 12),
      Row(children: [
        for (final a in [
          (Icons.edit_outlined, 'Ask a change', () => askForChange(context, d)),
          (Icons.mic_none, 'Voice note', () => _page('Tell us', TellUsPage(d))),
          (Icons.event_available, 'Book a call', () => _page('Meetings', MeetingsPage(d))),
          (Icons.upload_file, 'Send a file', () => _page('Files', const FilesPage())),
          (Icons.help_outline, 'Get help', () => _page('Help', HelpPage(d))),
        ])
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: a.$3,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(children: [
                  Container(width: 50, height: 50, decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16), border: Border.all(color: hair)), child: Icon(a.$1)),
                  const SizedBox(height: 6),
                  Text(a.$2, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ),
      ]),
      const SectionTitle('Needs you'),
      if (d.waitingPosts > 0) Card(color: blush, child: ListTile(leading: const Icon(Icons.fact_check_outlined), title: Text('${d.waitingPosts} posts for January', style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: const Text('Approve or ask for a change'), trailing: const Icon(Icons.chevron_right), onTap: () => _page('Approvals and calendar', ApprovalsPage(d)))),
      Card(color: sage, child: ListTile(leading: const Icon(Icons.summarize_outlined), title: const Text('November report is ready', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: const Text('3 wins and 1 thing to fix'), trailing: const Icon(Icons.chevron_right), onTap: () => _page('Reports', ReportsPage(d)))),
      for (final w in waiting) _workCard(w),
      for (final m in asked)
        Card(color: blush, child: ListTile(leading: const Icon(Icons.upload_file), title: Text('Send us: ${m.asks}', style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text('${m.who} is asking'), onTap: () => setState(() => tab = 3))),
      Card(color: butter, child: ListTile(leading: const Icon(Icons.receipt_long_outlined), title: const Text('Invoice due: \$600', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: const Text('30 Dec'), trailing: const Icon(Icons.chevron_right), onTap: () => _page('Payments', const PaymentsPage()))),
      const SectionTitle('This month'),
      Tile(
        color: sage,
        onTap: () => _page('Results', ResultsPage(d)),
        child: Row(children: [
          for (final r in results.take(3))
            Expanded(
              child: Column(children: [
                Text('${r.$2}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                Text(r.$1, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5)),
              ]),
            ),
        ]),
      ),
      const SectionTitle('Coming up'),
      for (final n in nextUp) Card(child: ListTile(leading: Text(n.$1, style: const TextStyle(fontWeight: FontWeight.w800)), title: Text(n.$2), subtitle: Text(n.$3))),
      const SectionTitle('Your team'),
      for (final t in d.team) Card(child: ListTile(leading: Avatar(t.$1), title: Text(t.$1, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(t.$2))),
    ]);
  }

  Widget _work() => _list([
        _head('Work'),
        Wrap(spacing: 8, children: [
          for (final f in const ['All', 'In progress', 'Waiting for you', 'Done'])
            ChoiceChip(label: Text(f), selected: filter == f, labelStyle: TextStyle(color: filter == f ? paper : ink, fontWeight: FontWeight.w600), checkmarkColor: paper, onSelected: (_) => setState(() => filter = f)),
        ]),
        const SizedBox(height: 8),
        for (final w in d.work.where((w) => filter == 'All' || w.status == filter)) _workCard(w),
      ]);

  Widget _changes() => _list([
        _head('Changes'),
        const Text('Everything you have asked us to change, and where it stands.', style: TextStyle(color: Colors.black54)),
        const SizedBox(height: 8),
        for (final c in d.changes)
          Card(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ListTile(title: Text(c.title, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text('${c.details}\n${c.when}'), isThreeLine: true, trailing: StatusChip(c.status)),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: (changeStatuses.indexOf(c.status) + 1) / 4, minHeight: 6, color: brand, backgroundColor: hair)),
              ),
              if (c.question != null)
                ListTile(
                  title: Text(c.question!),
                  subtitle: const Text('Your team is asking'),
                  trailing: FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                    onPressed: () async {
                      final answer = await askLine(context, c.question!);
                      if (answer != null && answer.isNotEmpty) d.changed(() { c.question = null; d.messages.add(Message(true, d.client, answer, 'Now')); });
                    },
                    child: const Text('Answer'),
                  ),
                ),
              if (c.status == 'Done')
                Padding(
                  padding: const EdgeInsets.only(left: 8, bottom: 6),
                  child: Row(children: [
                    for (var i = 1; i <= 5; i++)
                      IconButton(tooltip: '$i of 5', visualDensity: VisualDensity.compact, onPressed: () => d.changed(() => c.stars = i), icon: Icon(i <= c.stars ? Icons.star_rounded : Icons.star_outline_rounded, color: brand)),
                  ]),
                ),
            ]),
          ),
      ]);

  Widget _messages() => Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _head('Messages', actions: [
            IconButton(tooltip: 'Voice call', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CallScreen(d.team.first.$1))), icon: const Icon(Icons.call_outlined)),
            IconButton(tooltip: 'Video call', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CallScreen(d.team.first.$1, video: true))), icon: const Icon(Icons.videocam_outlined)),
            IconButton(tooltip: 'Voice note', onPressed: () => _page('Tell us', TellUsPage(d)), icon: const Icon(Icons.mic_none)),
          ]),
        ),
        Expanded(
          child: ListView(reverse: true, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
            for (final m in d.messages.reversed)
              Align(
                alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 300),
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: m.mine ? brand : card, borderRadius: BorderRadius.circular(18), border: m.mine ? null : Border.all(color: hair)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${m.who} · ${m.when}', style: TextStyle(fontSize: 11, color: m.mine ? Colors.white70 : Colors.black45)),
                    Text(m.text, style: TextStyle(fontSize: 15, color: m.mine ? Colors.white : ink)),
                    if (m.asks != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: m.answered ? const Text('Sent ✓', style: TextStyle(fontWeight: FontWeight.w800)) : OutlinedButton.icon(onPressed: () => d.send('📎 ${m.asks} (sample file)', answering: m), icon: const Icon(Icons.attach_file, size: 18), label: Text('Attach ${m.asks!.toLowerCase()}')),
                      ),
                  ]),
                ),
              ),
          ]),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(12, 6, 12, MediaQuery.of(context).viewInsets.bottom > 0 ? 8 : 100),
          child: Row(children: [
            IconButton(tooltip: 'Attach a file', onPressed: () => d.send('📎 Sample file'), icon: const Icon(Icons.attach_file)),
            Expanded(child: TextField(controller: input, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'Write to your team'))),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Send',
              onPressed: () {
                if (input.text.trim().isEmpty) return;
                d.send(input.text.trim());
                input.clear();
              },
              icon: const Icon(Icons.send_rounded),
            ),
          ]),
        ),
      ]);

  Widget _more() => _list([
        _head('More'),
        for (final m in <(IconData, String, String, Widget)>[
          (Icons.insights_outlined, 'Results', 'Visitors, calls, leads and reviews', ResultsPage(d)),
          (Icons.summarize_outlined, 'Reports', 'Your month, and each platform', ReportsPage(d)),
          (Icons.fact_check_outlined, 'Approvals and calendar', 'Posts waiting for your yes', ApprovalsPage(d)),
          (Icons.storefront_outlined, 'My business', 'Details and services', BusinessPage(d)),
          (Icons.receipt_long_outlined, 'Payments', 'Invoices and what is due', const PaymentsPage()),
          (Icons.folder_outlined, 'Files', 'Designs, reports and agreements', const FilesPage()),
          (Icons.videocam_outlined, 'Meetings', 'Join or ask for a call', MeetingsPage(d)),
          (Icons.autorenew, 'Website and renewals', 'Domain, hosting and backups', const RenewalsPage()),
          (Icons.help_outline, 'Help', 'Urgent problems and common questions', HelpPage(d)),
          (Icons.star_outline_rounded, 'Rate our work', 'Tell the owner how we are doing', const RatePage()),
        ])
          Card(child: ListTile(leading: Icon(m.$1), title: Text(m.$2, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(m.$3), trailing: const Icon(Icons.chevron_right), onTap: () => _page(m.$2, m.$4))),
      ]);

  Widget _alerts() => ListView(padding: const EdgeInsets.all(16), children: [
        for (final a in d.alerts) Card(child: ListTile(leading: const Icon(Icons.notifications_none_rounded), title: Text(a.$1), subtitle: Text(a.$2))),
      ]);

  Widget _profile() => ListView(padding: const EdgeInsets.all(20), children: [
        Center(child: Avatar(d.client, size: 80)),
        const SizedBox(height: 12),
        Text(d.client, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        Text(d.company, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
        const SizedBox(height: 20),
        Card(child: ListTile(leading: const Icon(Icons.lock_outline), title: const Text('Change password'), onTap: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Not part of the demo'))))),
        Card(
          child: ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Sign out'),
            onTap: () {
              Navigator.of(context).popUntil((r) => r.isFirst);
              widget.onSignOut();
            },
          ),
        ),
      ]);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: d,
        builder: (_, __) => Scaffold(
          extendBody: true,
          body: SafeArea(bottom: false, child: [_home, _work, _changes, _messages, _more][tab]()),
          floatingActionButton: tab == 2 ? Padding(padding: const EdgeInsets.only(bottom: 8), child: FloatingActionButton.extended(onPressed: () => askForChange(context, d), icon: const Icon(Icons.edit_outlined), label: const Text('Ask for a change'))) : null,
          bottomNavigationBar: Dock(
            selected: tab,
            onTap: (v) => setState(() => tab = v),
            items: const [(Icons.home_outlined, 'Home'), (Icons.task_alt, 'Work'), (Icons.edit_note_rounded, 'Changes'), (Icons.chat_bubble_outline, 'Messages'), (Icons.apps_rounded, 'More')],
          ),
        ),
      );
}

Future<void> askForChange(BuildContext context, ClientData data, {Work? about}) async {
  final title = TextEditingController(), details = TextEditingController();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheet) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(sheet).viewInsets.bottom + 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(about == null ? 'Ask for a change' : 'Change: ${about.title}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        TextField(controller: title, decoration: const InputDecoration(labelText: 'What should change?')),
        const SizedBox(height: 10),
        TextField(controller: details, minLines: 3, maxLines: 6, decoration: const InputDecoration(labelText: 'Tell us more')),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: () {
            if (title.text.trim().isEmpty) return;
            data.askChange(title.text.trim(), details.text.trim(), about: about);
            Navigator.pop(sheet);
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sent. Your team has been told.')));
          },
          child: const Text('Send to the team'),
        ),
      ]),
    ),
  );
}

class WorkScreen extends StatelessWidget {
  final ClientData data;
  final Work work;
  const WorkScreen(this.data, this.work, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: data,
        builder: (_, __) => Scaffold(
          appBar: AppBar(title: const Text('Work', style: TextStyle(fontWeight: FontWeight.w800))),
          body: SafeArea(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Text(work.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerLeft, child: StatusChip(work.status)),
              const SizedBox(height: 10),
              Text(work.about),
              const SizedBox(height: 6),
              Text('${work.owner} is working on it · due ${work.due}', style: const TextStyle(color: Colors.black54)),
              const SectionTitle('Progress'),
              for (final s in work.steps) ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: Icon(s.$2 ? Icons.check_circle : Icons.circle_outlined, color: s.$2 ? brand : Colors.black26), title: Text(s.$1)),
              const SizedBox(height: 10),
              if (work.status == 'Waiting for you') FilledButton.icon(onPressed: () => data.approve(work), icon: const Icon(Icons.thumb_up_alt_outlined), label: const Text('Approve')),
              const SizedBox(height: 8),
              OutlinedButton.icon(onPressed: () => askForChange(context, data, about: work), icon: const Icon(Icons.edit_outlined), label: const Text('Ask for a change')),
              if (work.updates.isNotEmpty) const SectionTitle('Updates'),
              for (final u in work.updates) Card(child: ListTile(title: Text(u.$2), subtitle: Text(u.$1))),
            ]),
          ),
        ),
      );
}
