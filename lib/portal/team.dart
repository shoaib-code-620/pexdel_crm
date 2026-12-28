// The team's side of the client portal, as in the approved mockup.
import 'package:flutter/material.dart';
import '../theme.dart' show Avatar, StatusChip, topBar;
import 'client.dart';
import 'data.dart';
import 'kit.dart';
import 'pages.dart';

const _sections = ['Overview', 'Clients', 'Reports', 'Inbox', 'Templates', 'Team'];
const _clients = [('Northside Dental', 'Healthcare', 'On'), ('BlueRidge Roofing', 'Home services', 'On'), ('Harbor Auto Care', 'Automotive', 'Invited'), ('Maple Home Care', 'Healthcare', 'Invited'), ('Summit Landscaping', 'Home services', 'Off')];
const _platforms = ['SEO', 'Google Business', 'Social', 'Ads', 'Overall'];

class TeamPortal extends StatefulWidget {
  const TeamPortal({super.key});
  @override
  State<TeamPortal> createState() => _TeamState();
}

class _TeamState extends State<TeamPortal> {
  int section = 0;

  Widget _stat(String name, String value, String note) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(name, style: const TextStyle(color: muted, fontSize: 13)), Text(value, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)), Text(note, style: const TextStyle(fontSize: 12, color: muted))]),
        ),
      );

  List<Widget> _overview() {
    final open = portal.requests.where((r) => r.stage < 3).length, urgent = portal.requests.where((r) => r.urgent && r.stage < 3).length;
    return [
      Row(children: [Expanded(child: _stat('Active clients', '24', '18 with portal access')), Expanded(child: _stat('Reports due', '7', '3 links missing'))]),
      Row(children: [Expanded(child: _stat('Open requests', '$open', '$urgent urgent')), Expanded(child: _stat('Reply time', '3h', 'Target 4h'))]),
      const Heading('Needs attention'),
      for (final n in const [('BlueRidge Roofing', 'Social report link missing', 'Ali', 'Due today'), ('Harbor Auto Care', 'Voice note not answered', 'Sara', 'Urgent'), ('Northside Dental', 'Waiting for client reply', 'Ali', 'Waiting'), ('Maple Home Care', 'Portal invite not opened', 'Sara', 'Follow up')])
        Card(child: ListTile(title: Text(n.$1, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text('${n.$2} · ${n.$3}'), trailing: StatusChip(n.$4))),
      const Heading('Today'),
      for (final t in const [('6:00 PM report run', 'Sends published reports to clients'), ('2:00 PM link check', 'Alerts the team about missing links'), ('2 new portal logins', 'Invites accepted')])
        Card(child: ListTile(leading: const Icon(Icons.schedule), title: Text(t.$1), subtitle: Text(t.$2))),
    ];
  }

  List<Widget> _clientsAccess() => [
        for (final c in _clients) Card(child: ListTile(title: Text(c.$1, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(c.$2), trailing: StatusChip(c.$3))),
        const Heading('What Northside Dental can see'),
        Card(
          child: Column(children: [
            for (final a in portal.access.entries) SwitchListTile(title: Text(a.key), value: a.value, onChanged: (v) => portal.changed(() => portal.access[a.key] = v)),
          ]),
        ),
        const SizedBox(height: 8),
        FireButton('Preview as client', icon: Icons.visibility_outlined, onTap: () {
          if (portal.access['Portal access'] != true) return toast(context, 'Portal access is off for this client');
          Navigator.push(context, MaterialPageRoute(builder: (_) => const ClientPortal()));
        }),
      ];

  Future<void> _addLink() async {
    var client = _clients.first.$1, platform = _platforms.first;
    final link = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Add a report link'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(initialValue: client, isExpanded: true, items: [for (final c in _clients) DropdownMenuItem(value: c.$1, child: Text(c.$1))], onChanged: (v) => client = v!),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(initialValue: platform, isExpanded: true, items: [for (final p in _platforms) DropdownMenuItem(value: p, child: Text(p))], onChanged: (v) => platform = v!),
          const SizedBox(height: 8),
          TextField(controller: link, decoration: const InputDecoration(labelText: 'Report link')),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save link'))],
      ),
    );
    if (ok == true && link.text.trim().isNotEmpty) portal.changed(() => portal.links[client]!.add(platform));
  }

  List<Widget> _publishing() => [
        const Heading('Report links · November 2026'),
        for (final c in portal.links.entries)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.key, style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [for (final p in _platforms) StatusChip('$p ${c.value.contains(p) ? '· added' : '· missing'}')]),
              ]),
            ),
          ),
        const SizedBox(height: 8),
        FireButton('Add or edit a link', icon: Icons.add_link, onTap: _addLink),
        const Heading('How it flows, once the server does it'),
        for (final s in const [('1. Link added', 'Here, or picked up from the report sheet'), ('2. Portal updates', 'The client sees it under monthly reports'), ('3. Overall report', 'Built from the platform reports, checked by the team'), ('4. Client notified', 'Email and app notification after publishing')])
          Card(child: ListTile(title: Text(s.$1), subtitle: Text(s.$2))),
      ];

  List<Widget> _inbox() => [
        const Heading('From Northside Dental'),
        for (final r in portal.requests)
          Card(
            child: ListTile(
              title: Text(r.title, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${r.note} · ${stagesOfRequest[r.stage]}'),
              trailing: r.stage == 3
                  ? const StatusChip('Done')
                  : TextButton(onPressed: () => portal.changed(() => r.stage++), child: Text('Move to ${stagesOfRequest[r.stage + 1]}', textAlign: TextAlign.center)),
            ),
          ),
        const Heading('Chat'),
        for (final m in portal.messages.reversed.take(5))
          Card(child: ListTile(leading: Avatar(m.mine ? portal.business : portal.manager, size: 34), title: Text(m.voiceSeconds != null ? 'Voice note, 0:${m.voiceSeconds}' : m.file ?? m.text), subtitle: Text(m.mine ? 'From the client' : 'From the team'))),
        const SizedBox(height: 8),
        SoftButton('Reply to the client', onTap: () async {
          final c = TextEditingController();
          final text = await showDialog<String>(
            context: context,
            builder: (d) => AlertDialog(
              title: const Text('Reply'),
              content: TextField(controller: c, autofocus: true, minLines: 2, maxLines: 5),
              actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Send'))],
            ),
          );
          if (text != null && text.isNotEmpty) portal.say(Msg(false, text));
        }),
      ];

  List<Widget> _templates() => [
        const Heading('One structure, many businesses'),
        for (final t in const [('Healthcare', 'Calls, bookings, reviews'), ('Home services', 'Leads, service areas, ads'), ('Automotive', 'Calls, directions, offers'), ('E-commerce', 'Sales, traffic, product ads'), ('UGC platform (ViewRec)', 'Creators, videos, campaigns'), ('Blank', 'Start with any modules')])
          Card(child: ListTile(title: Text(t.$1, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(t.$2), trailing: TextButton(onPressed: () => toast(context, 'New clients cannot be created until the server has this'), child: const Text('Use')))),
      ];

  List<Widget> _team() => [
        const Heading('Team roles'),
        for (final r in const [('Owner', 'Everything, including access and settings'), ('Manager', 'Turn the portal on for clients, publish reports'), ('Team member', 'Add links, reply to assigned clients'), ('Client', 'See only their own business')])
          Card(child: ListTile(title: Text(r.$1, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(r.$2))),
        const Heading('Connections needed'),
        for (final c in const [('Systematic CRM', 'Clients, tasks and queries'), ('Report sheet', 'Monthly report links'), ('Email and Google Chat', 'Notifications'), ('Phone app', 'Push notifications')])
          Card(child: ListTile(leading: const Icon(Icons.link_off), title: Text(c.$1), subtitle: Text('${c.$2} · not connected'))),
      ];

  @override
  Widget build(BuildContext context) => Theme(
        data: portalTheme(),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: topBar(context, 'Client Portal'),
          body: watch((context) => ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 180), children: [
                const Align(alignment: Alignment.centerLeft, child: SampleTag()),
                const SizedBox(height: 8),
                Wrap(spacing: 6, children: [
                  for (var i = 0; i < _sections.length; i++)
                    ChoiceChip(label: Text(_sections[i]), selected: section == i, showCheckmark: false, selectedColor: flame, labelStyle: TextStyle(color: section == i ? Colors.white : navy, fontWeight: FontWeight.w700), onSelected: (_) => setState(() => section = i)),
                ]),
                const SizedBox(height: 4),
                ...[_overview, _clientsAccess, _publishing, _inbox, _templates, _team][section](),
              ])),
        ),
      );
}
