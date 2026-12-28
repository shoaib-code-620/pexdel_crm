// The client side's sample data. The server has no client accounts yet, so nothing here is real, saved or
// sent. One copy is shared, so what the client does shows up in the team panel.
import 'package:flutter/foundation.dart';

/// Sample sign-in for the client side, until the server has real client accounts.
const demoClientEmail = 'client@northside.example';
const demoClientPassword = 'Client@123';

bool isDemoClient(String email, String password) => email.trim().toLowerCase() == demoClientEmail && password == demoClientPassword;

const changeStatuses = ['Sent', 'In progress', 'Ready for you', 'Done'];

class Post {
  final String headline, line, where, date;
  final int day;
  String? answer; // Approved, or the change asked for
  Post(this.headline, this.line, this.where, this.date, this.day);
}

class Lead {
  final String about, how, action;
  bool done = false;
  Lead(this.about, this.how, this.action);
}

class Report {
  final String name, headline;
  final List<(String, String)> numbers;
  final String words;
  const Report(this.name, this.headline, this.numbers, this.words);
}

const reports = [
  Report('SEO', '8 new keywords on page 1', [('Keywords on page 1', '24'), ('New this month', '8'), ('Visits from search', '1,940')], 'Eight more searches now show you on the first page.'),
  Report('Google Business', '4 posts, 11 new reviews', [('Profile views', '5,210'), ('New reviews', '11'), ('Rating', '4.8')], 'More people saw your profile, and eleven new reviews came in.'),
  Report('Social media', '12 posts published', [('People reached', '12.4k'), ('Posts', '12'), ('Reply time', '9h')], 'Reach is up. Replies to comments are slow, and we are fixing that.'),
  Report('Google Ads', 'Cost per lead down \$2', [('Cost per lead', '\$18'), ('Leads from ads', '31'), ('Spend', '\$558')], 'Each lead from ads now costs two dollars less.'),
  Report('Website', 'Pages load faster', [('Visitors', '1,240'), ('Load time', '1.8 s'), ('Forms sent', '22')], 'The site opens faster, so fewer people leave before it loads.'),
];

const monthSummary = 'November was a good month. Ninety six people called or wrote to you, seven more than last month. Most of them found you on Google. '
    'One thing to improve: replies on social media are slow. Next month we run a teeth whitening campaign.';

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
  String? question; // the team needs an answer
  int stars = 0;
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
    Change('Holiday opening hours', 'Show the right hours over the holidays.', '23 Dec', 'In progress')..question = 'Are you closed on 31 December?',
  ];

  final messages = <Message>[
    Message(false, 'Daniyal', 'Welcome, Sarah. You can follow every step of your project here.', '1 Dec'),
    Message(false, 'Hira', 'Could you send us your logo in high quality?', '23 Dec', asks: 'Your logo'),
  ];

  final alerts = <(String, String)>[
    ('Urgent: missed call', 'Now'),
    ('4 posts need your approval', 'Before 30 Dec'),
    ('November report is ready', 'Today'),
    ('New 5-star review', 'Today'),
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

  final posts = [
    Post('New year, new smile', 'Book your January check-up today.', 'Instagram', '2 January', 2),
    Post('We open Saturdays', 'Now seeing patients 9 to 2 on Saturdays.', 'Google', '9 January', 9),
    Post('Whitening offer', 'A brighter smile this January.', 'Facebook', '16 January', 16),
    Post('Meet the team', 'The people looking after you.', 'Instagram', '23 January', 23),
  ];
  final leads = [
    Lead('Teeth cleaning', 'Missed call · 10 min ago', 'Call back'),
    Lead('Braces price', 'Website form · 2 hours ago', 'Reply'),
    Lead('Appointment', 'Google message · today', 'Reply'),
  ];
  String? reviewReply;

  // what the team panel switches on and off for this client
  final access = <String, bool>{'Portal access': true, 'SEO': true, 'Google Business': true, 'Social media': true, 'Google Ads': true, 'Website': true};
  final links = <String, Set<String>>{
    'Brightline Dental': {'SEO', 'Google Business', 'Social', 'Ads', 'Overall'},
    'BlueRidge Roofing': {'SEO', 'Google Business', 'Ads'},
    'Harbor Auto Care': {'SEO', 'Ads'},
    'Maple Home Care': {'SEO', 'Google Business', 'Social', 'Ads', 'Overall'},
    'Summit Landscaping': {},
  };

  int get waitingPosts => posts.where((p) => p.answer == null).length;
  List<Report> get shownReports => [for (final r in reports) if (access[r.name] != false) r];

  void answerPost(Post p, String answer) {
    p.answer = answer;
    if (answer != 'Approved') changes.insert(0, Change('Post: ${p.headline}', answer, 'Now', 'Sent'));
    notifyListeners();
  }

  void changed(VoidCallback change) {
    change();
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

/// The one shared copy.
var portal = ClientData();
