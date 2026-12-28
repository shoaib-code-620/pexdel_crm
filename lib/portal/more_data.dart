// More made-up sample data for the client demo.

/// This month against last month.
const results = <(String, int, int)>[('Website visitors', 1240, 910), ('Phone calls', 86, 61), ('Booking requests', 34, 19), ('Google map views', 3900, 3100)];
const months = ['Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const visitors = [420, 510, 640, 760, 910, 1240];

/// Search words and the place on Google, now and a month ago (lower is better).
const rankings = <(String, int, int)>[('dentist near me', 4, 11), ('teeth whitening', 7, 9), ('emergency dentist', 3, 8), ('dental implants', 12, 18)];

const nextUp = <(String, String, String)>[
  ('28 Dec', 'Booking form ready to test', 'We will ask you to try it'),
  ('5 Jan', 'Services pages ready', 'For your approval'),
  ('15 Jan', 'Website goes live', 'With a training call for your staff'),
];

class Invoice {
  final String number, what, amount, date, status;
  const Invoice(this.number, this.what, this.amount, this.date, this.status);
}

const invoices = [
  Invoice('INV-1042', 'Website, second stage', '\$600', 'Due 30 Dec', 'Unpaid'),
  Invoice('INV-1031', 'Local SEO, December', '\$250', 'Paid 1 Dec', 'Paid'),
  Invoice('INV-1017', 'Website, first stage', '\$600', 'Paid 4 Nov', 'Paid'),
];

const files = <(String, String, String)>[
  ('Designs', 'Home page design v2.pdf', 'Hira · today'),
  ('Reports', 'November SEO report.pdf', 'Daniyal · 2 Dec'),
  ('Agreements', 'Service agreement.pdf', 'Signed 28 Oct'),
  ('From you', 'Clinic photos.zip', 'You · 10 Nov'),
];

/// What runs out and when. Passwords are never shown here.
const renewals = <(String, String, String)>[
  ('Domain name', 'brightlinedental.example', 'Renews 12 Mar'),
  ('Hosting', 'Business plan', 'Renews 1 Apr'),
  ('Security certificate', 'Active', 'Renews by itself'),
  ('Care plan', 'Updates and backups, weekly', 'Last backup today'),
];

const questions = <(String, String)>[
  ('How long does a change take?', 'Small changes take 1 to 2 working days. We tell you if it needs longer.'),
  ('My website is down. What do I do?', 'Tap "Report an urgent problem". The team lead and owner are told at once.'),
  ('Who can see my project?', 'Only you and the people in your team at Systematic IT Solutions.'),
  ('How do I pay an invoice?', 'Use the way agreed in your service agreement, then we mark it paid here.'),
];
