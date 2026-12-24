// Made-up sample data for the client demo. Nothing here is saved or sent anywhere.
import 'package:flutter/foundation.dart';

class Work {
  final String title, about, due, owner;
  String status; // In progress, Waiting for you, Done, Not started
  final List<(String, bool)> steps;
  final List<(String, String)> updates; // who and when, what
  Work(this.title, this.about, this.due, this.owner, this.status, this.steps, this.updates);
}

class Change {
  final String title, details, when;
  String status; // Sent, In progress, Ready for you, Done
  Change(this.title, this.details, this.when, this.status);
}

class Message {
  final bool mine;
  final String who, text, when;
  final String? asks; // the team is asking for this
  bool answered = false;
  Message(this.mine, this.who, this.text, this.when, {this.asks});
}

class ClientData extends ChangeNotifier {
  final client = 'Sarah Miller', company = 'Brightline Dental', project = 'New website and local SEO';
  final team = const [('Daniyal', 'Project lead'), ('Hira', 'Designer'), ('Usman', 'Developer'), ('Owner', 'Systematic IT Solutions')];
  final stages = const ['Planning', 'Design', 'Build', 'Testing', 'Launch'];
  final stage = 2;

  final work = <Work>[
    Work('Home page design', 'The look of the first page: photos, services and the booking button.', '20 Dec', 'Hira', 'Waiting for you',
        [('First draft', true), ('Your comments added', true), ('Your approval', false)], [('Hira · today', 'The new design is ready. Please look and approve, or ask for a change.')]),
    Work('Online booking form', 'Patients choose a service, a day and a time.', '30 Dec', 'Usman', 'In progress',
        [('Form fields', true), ('Calendar', false), ('Email to your front desk', false)], [('Usman · yesterday', 'The form works. Now connecting the calendar.')]),
    Work('Services pages', 'One page for each treatment you offer.', '5 Jan', 'Usman', 'In progress', [('Text written', true), ('Pages built', false)], []),
    Work('Google Business profile', 'Correct address, hours and photos so people find you.', '12 Dec', 'Daniyal', 'Done', [('Claimed', true), ('Updated', true)], [('Daniyal · 12 Dec', 'Done. Your new hours are showing on Google.')]),
    Work('Launch and training', 'Put the site live and show your team how to use it.', '15 Jan', 'Daniyal', 'Not started', [('Go live', false), ('Training call', false)], []),
  ];

  final changes = <Change>[
    Change('Use a warmer blue', 'The blue on the header feels cold.', '18 Dec', 'Done'),
    Change('Add our second branch', 'Show both addresses on the contact page.', '22 Dec', 'In progress'),
  ];

  final messages = <Message>[
    Message(false, 'Daniyal', 'Welcome, Sarah. You can follow every step of your project here.', '1 Dec'),
    Message(false, 'Hira', 'Could you send us your logo in high quality?', '23 Dec', asks: 'Your logo'),
  ];

  final alerts = <(String, String)>[
    ('Home page design is ready for you', 'Today'),
    ('Hira is asking for your logo', 'Yesterday'),
    ('Google Business profile is done', '12 Dec'),
  ];

  /// Title, when, and whether it is confirmed.
  final meetings = <(String, String, bool)>[('Design review', 'Mon 28 Dec at 11:00 AM · with Daniyal and Hira', true)];

  void askMeeting(String when) {
    meetings.add(('Meeting you asked for', when, false));
    alerts.insert(0, ('Your meeting request was sent', 'Now'));
    notifyListeners();
  }

  int get progress => (work.expand((w) => w.steps).where((s) => s.$2).length * 100 / work.expand((w) => w.steps).length).round();

  void approve(Work w) {
    w.status = 'Done';
    for (var i = 0; i < w.steps.length; i++) {
      w.steps[i] = (w.steps[i].$1, true);
    }
    w.updates.insert(0, ('You · now', 'Approved. ${w.owner}, your team lead and the owner have been told.'));
    notifyListeners();
  }

  void askChange(String title, String details, {Work? about, bool urgent = false}) {
    changes.insert(0, Change(title, details, urgent ? 'Now · urgent' : 'Now', 'Sent'));
    if (about != null) {
      about.status = 'In progress';
      about.updates.insert(0, ('You · now', 'Asked for a change: $title'));
    }
    alerts.insert(0, ('Your change was sent to the team', 'Now'));
    notifyListeners();
  }

  void send(String text, {Message? answering}) {
    answering?.answered = true;
    messages.add(Message(true, client, text, 'Now'));
    notifyListeners();
  }
}
