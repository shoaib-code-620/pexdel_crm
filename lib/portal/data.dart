// The client portal's sample data. The server has no client accounts yet, so nothing here is real,
// saved or sent. One copy is shared, so what the client does shows up in the team panel.
import 'package:flutter/foundation.dart';

/// Sample sign-in for the client side, until the server has real client accounts.
const demoClientEmail = 'client@northside.example';
const demoClientPassword = 'Client@123';

bool isDemoClient(String email, String password) => email.trim().toLowerCase() == demoClientEmail && password == demoClientPassword;

const stagesOfRequest = ['Received', 'Working', 'Review', 'Done'];

class Request {
  final String title;
  String note;
  int stage; // index into stagesOfRequest
  String? question;
  int stars = 0;
  final bool urgent;
  Request(this.title, this.note, this.stage, {this.question, this.urgent = false});
}

class Post {
  final String headline, line, where, date;
  final int day, colour;
  String? answer; // Approved, or the change asked for
  Post(this.headline, this.line, this.where, this.date, this.day, this.colour);
}

class Msg {
  final bool mine;
  final String text;
  final String? file;
  final int? voiceSeconds;
  const Msg(this.mine, this.text, {this.file, this.voiceSeconds});
}

class Lead {
  final String about, how, action;
  bool done = false;
  Lead(this.about, this.how, this.action);
}

class Report {
  final String name, headline;
  final int colour;
  final List<(String, String)> numbers;
  final String words;
  const Report(this.name, this.headline, this.colour, this.numbers, this.words);
}

const reports = [
  Report('SEO', '8 new keywords on page 1', 0xFF05603A, [('Keywords on page 1', '24'), ('New this month', '8'), ('Visits from search', '1,940')], 'Eight more searches now show you on the first page. "Emergency dentist" is in the top three.'),
  Report('Google Business', '4 posts, 11 new reviews', 0xFF1656B0, [('Profile views', '5,210'), ('New reviews', '11'), ('Rating', '4.8')], 'More people saw your profile, and eleven new reviews came in.'),
  Report('Social media', '12 posts published', 0xFF9D1F63, [('People reached', '12.4k'), ('Posts', '12'), ('Reply time', '9h')], 'Reach is up. Replies to comments are slow, and we are fixing that.'),
  Report('Google Ads', 'Cost per lead down \$2', 0xFF92400E, [('Cost per lead', '\$18'), ('Leads from ads', '31'), ('Spend', '\$558')], 'Each lead from ads now costs two dollars less.'),
  Report('Website', 'Pages load faster', 0xFF3F2F86, [('Visitors', '3,480'), ('Load time', '1.8 s'), ('Forms sent', '22')], 'The site opens faster, so fewer people leave before it loads.'),
];

const monthShort = ['Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov'];
const contacts = [52, 58, 56, 71, 89, 96];
const monthSummary = 'November was a good month. Ninety six people called or wrote to you, seven more than last month. Most of them found you on Google. '
    'One thing to improve: replies on social media are slow. Next month we run a teeth whitening campaign.';

const invoices = [
  ('INV-1042', 'Website, second stage', '\$600', 'Due 30 Dec', 'Unpaid'),
  ('INV-1031', 'SEO and social, December', '\$450', 'Paid 1 Dec', 'Paid'),
  ('INV-1017', 'Website, first stage', '\$600', 'Paid 4 Nov', 'Paid'),
];

const renewals = [
  ('Domain name', 'northsidedental.example', 'Renews 12 Mar'),
  ('Hosting', 'Business plan', 'Renews 1 Apr'),
  ('Security certificate', 'Active', 'Renews by itself'),
  ('Care plan', 'Updates and backups, weekly', 'Last backup today'),
];

const faqs = [
  ('How long does a change take?', 'Small changes take 1 to 2 working days. We tell you if it needs longer.'),
  ('My website is down. What do I do?', 'Send an urgent request from Help. Your account manager and the owner are told at once.'),
  ('Who can see my business?', 'Only you and your team at Systematic IT Solutions.'),
  ('Do I need a phone app?', 'No. The same login works on the website, once it is live.'),
];

class PortalData extends ChangeNotifier {
  final business = 'Northside Dental';
  final manager = 'Sara';

  final posts = [
    Post('New year, new smile', 'Book your January check-up today.', 'Instagram', '2 January', 2, 0xFF9D1F63),
    Post('We open Saturdays', 'Now seeing patients 9 to 2 on Saturdays.', 'Google', '9 January', 9, 0xFF1656B0),
    Post('Whitening offer', 'A brighter smile this January.', 'Facebook', '16 January', 16, 0xFF3F2F86),
    Post('Meet the team', 'The people looking after you.', 'Instagram', '23 January', 23, 0xFF05603A),
  ];

  final requests = [
    Request('January offer banner', 'Sara is working on it · due 26 Dec', 1),
    Request('Holiday opening hours', 'Your team asked a question', 2, question: 'Are you closed on 31 December?'),
    Request('Add a new doctor', 'Received today', 0),
    Request('Fix contact form', 'Done 18 Dec', 3),
  ];

  final messages = <Msg>[
    const Msg(false, 'Your January posts are ready for you to check.'),
    const Msg(false, '4 designs · 2.1 MB', file: 'January-posts.pdf'),
    const Msg(true, 'Please change the offer on the third post.'),
    const Msg(true, '', voiceSeconds: 24),
    const Msg(false, 'Done. Here is the new one.'),
    const Msg(false, '840 KB', file: 'Post-3-v2.png'),
  ];

  final files = <(String, String)>[
    ('January-posts.pdf', 'From Sara · today'),
    ('Post-3-v2.png', 'From Sara · today'),
    ('Clinic-photos.zip', 'From you · 18 Dec'),
    ('November-report.pdf', 'Report · 1 Dec'),
    ('Logo.png', 'From you · 2 Dec'),
  ];

  final leads = [
    Lead('Teeth cleaning', 'Missed call · 10 min ago', 'Call back'),
    Lead('Braces price', 'Website form · 2 hours ago', 'Reply'),
    Lead('Appointment', 'Google message · today', 'Reply'),
  ];

  final meetings = <(String, String, bool)>[('Account review', 'Monday · 7:00 PM with Sara', true)];
  final alerts = <(String, String)>[
    ('Urgent: missed call', 'A new patient tried to reach you · now'),
    ('4 posts need approval', 'Before 30 December'),
    ('Your team replied', 'Holiday opening hours'),
    ('November report is ready', 'Tap to hear your month'),
    ('New 5-star review', 'Reply suggested'),
  ];
  String? reviewReply;
  int rating = 0;

  // what the team panel switches on and off for this client
  final access = <String, bool>{'Portal access': true, 'SEO': true, 'Google Business Profile': true, 'Social media': true, 'Google Ads': true, 'Website': true, 'Internal notes': false};
  final links = <String, Set<String>>{
    'Northside Dental': {'SEO', 'Google Business', 'Social', 'Ads', 'Overall'},
    'BlueRidge Roofing': {'SEO', 'Google Business', 'Ads'},
    'Harbor Auto Care': {'SEO', 'Ads'},
    'Maple Home Care': {'SEO', 'Google Business', 'Social', 'Ads', 'Overall'},
    'Summit Landscaping': {},
  };

  int get waitingPosts => posts.where((p) => p.answer == null).length;
  Request? get question => requests.where((r) => r.question != null).firstOrNull;
  List<Report> get shownReports => [for (final r in reports) if (access[r.name == 'Google Business' ? 'Google Business Profile' : r.name] != false) r];

  void answerPost(Post p, String answer) {
    p.answer = answer;
    if (answer != 'Approved') requests.insert(0, Request('Change: ${p.headline}', answer, 0));
    notifyListeners();
  }

  void addRequest(String title, {bool urgent = false}) {
    requests.insert(0, Request(title, urgent ? 'Sent just now · urgent' : 'Sent just now', 0, urgent: urgent));
    messages.add(Msg(true, title));
    alerts.insert(0, ('Your request was received', title));
    notifyListeners();
  }

  void answerQuestion(Request r, String answer) {
    r.question = null;
    r.note = 'You answered: $answer';
    notifyListeners();
  }

  void say(Msg m) {
    messages.add(m);
    notifyListeners();
  }

  void addFile(String name, String from) {
    files.insert(0, (name, from));
    notifyListeners();
  }

  void askMeeting(String when) {
    meetings.add(('Meeting you asked for', when, false));
    notifyListeners();
  }

  void changed(VoidCallback change) {
    change();
    notifyListeners();
  }
}

/// The one shared copy.
final portal = PortalData();
