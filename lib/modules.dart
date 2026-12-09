import 'package:flutter/material.dart';

enum FT { text, number, phone, email, multiline, select, date }

class Fld {
  final String key, label;
  final FT type;
  final List<String> options;
  final String? optionsKey; // options supplied at runtime (employees, leave_types...)
  final bool required;
  const Fld(this.key, this.label, {this.type = FT.text, this.options = const [], this.optionsKey, this.required = false});
}

/// A one-tap status change shown in the edit sheet (e.g. Approve / Reject).
class RecAction {
  final String label, key, value;
  const RecAction(this.label, this.key, this.value);
}

/// Describes one CRM section so a single generic screen can list/add/edit it.
class ModuleConfig {
  final String id, title, singular, emptyText;
  final IconData icon;
  final List<Fld> fields;
  final String titleKey;
  final List<String> subKeys;
  final String? amountKey, statusKey;
  final List<RecAction> actions;
  const ModuleConfig(this.id, this.title, this.singular, this.icon, this.fields,
      {required this.titleKey, this.subKeys = const [], this.amountKey, this.statusKey, this.actions = const [], this.emptyText = 'Nothing here yet.'});

  List<String> get statusOptions => statusKey == null ? [] : fields.firstWhere((f) => f.key == statusKey).options;
}

const dealStatuses = ['WON', 'LOST', 'PENDING', 'DRAFT'];
const clientStatuses = ['Active Customer', 'On Hold', 'Charge Back', 'Case Study', 'Deactivated', 'Win Back', 'Dispatched Sales', 'Pending Sales', 'On Hold (Sales)'];

class Modules {
  static ModuleConfig? byId(String id) => switch (id) {
        'deals' => deals, 'leads' => leads, 'viewrec' => viewrec, 'team' => team,
        'email_templates' => emailTemplates, 'emails' => emails, 'training' => training, 'moments' => moments,
        'shifts' => shifts, 'holidays' => holidays, 'departments' => departments, 'leave_types' => leaveTypes,
        'leaves' => leaves, 'kpis' => kpis, 'jds' => jds, 'break_appeals' => breakAppeals, 'tickets' => tickets,
        'transferred' => transferred, 'categories' => categories, 'states' => states, 'headlines' => headlines,
        _ => null,
      };

  // Card number / CVV fields from the CRM deal form are deliberately not copied into the app.
  static const deals = ModuleConfig('deals', 'Deals & Activity', 'Deal', Icons.handshake_outlined, [
    Fld('name', 'Client / project', required: true),
    Fld('value', 'Total amount', type: FT.number, required: true),
    Fld('charge_payment', 'Charged amount', type: FT.number),
    Fld('remaining_payment', 'Remaining amount', type: FT.number),
    Fld('closed_by', 'Agent', optionsKey: 'agents', type: FT.select),
    Fld('closer_by', 'Closer', optionsKey: 'closers', type: FT.select),
    Fld('status', 'Status', type: FT.select, options: dealStatuses),
    Fld('client_status', 'Client status', type: FT.select, options: clientStatuses),
    Fld('business_owner_name', 'Owner name'),
    Fld('business_number', 'Business number', type: FT.phone),
    Fld('personal_number', 'Personal number', type: FT.phone),
    Fld('business_email', 'Business email', type: FT.email),
    Fld('personal_email', 'Personal email', type: FT.email),
    Fld('business_hours', 'Business hours'),
    Fld('yelp_link', 'Yelp link'),
    Fld('google_link', 'Google link'),
    Fld('business_address', 'Business address', type: FT.multiline),
    Fld('areas_covered', 'Areas covered', type: FT.multiline),
    Fld('services_offered', 'Services offered', type: FT.multiline),
  ], titleKey: 'name', subKeys: ['closed_by', 'business_owner_name'], amountKey: 'value', statusKey: 'status', emptyText: 'No deals yet.\nAdd your first deal, or wait for the floor to close one.');

  static const leads = ModuleConfig('leads', 'Calling Leads', 'Lead', Icons.contact_phone_outlined, [
    Fld('name', 'Contact name', required: true),
    Fld('business_name', 'Business'),
    Fld('phone', 'Phone', type: FT.phone),
    Fld('email', 'Email', type: FT.email),
    Fld('trade', 'Trade', type: FT.select, optionsKey: 'categories'),
    Fld('state', 'State', type: FT.select, optionsKey: 'states'),
    Fld('city', 'City'),
    Fld('address', 'Address'),
    Fld('website', 'Website'),
    Fld('source', 'Source'),
    Fld('status', 'Call status', type: FT.select, options: ['No Answer', 'Callback Scheduled', 'Interested', 'Not Interested']),
    Fld('notes', 'Notes', type: FT.multiline),
  ], titleKey: 'business_name', subKeys: ['name', 'phone', 'trade', 'state'], statusKey: 'status', emptyText: 'No leads on the calling list.');

  static const viewrec = ModuleConfig('viewrec', 'Viewrec Signups', 'Signup', Icons.how_to_reg_outlined, [
    Fld('name', 'Name', required: true),
    Fld('business_name', 'Business'),
    Fld('phone', 'Phone', type: FT.phone),
    Fld('email', 'Email', type: FT.email),
    Fld('trade', 'Trade', type: FT.select, optionsKey: 'categories'),
    Fld('state', 'State', type: FT.select, optionsKey: 'states'),
    Fld('city', 'City'),
    Fld('website', 'Website'),
    Fld('notes', 'Notes', type: FT.multiline),
    Fld('status', 'Status', type: FT.select, options: ['New', 'Verified', 'Active', 'Dropped']),
  ], titleKey: 'name', subKeys: ['business_name', 'trade', 'state', 'created_by'], statusKey: 'status', emptyText: 'No free signups yet.\nUse “New signup” to add one.');

  static const team = ModuleConfig('team', 'Sales Team', 'Member', Icons.groups_outlined, [
    Fld('name', 'Name', required: true),
    Fld('sudo_name', 'Floor name'),
    Fld('employee_id_number', 'Employee ID'),
    Fld('role', 'Role', type: FT.select, options: ['Sales Agent', 'Floor Manager', 'Closer']),
    Fld('id_card_number', 'ID card number'),
    Fld('goal', 'Monthly goal (\$)', type: FT.number),
    Fld('transfers', 'Transfers', type: FT.number),
    Fld('contract_type', 'Contract', type: FT.select, options: ['Probation', 'Permanent']),
  ], titleKey: 'name', subKeys: ['sudo_name', 'contract_type'], amountKey: 'goal', statusKey: 'role', emptyText: 'No team members.');

  static const emailTemplates = ModuleConfig('email_templates', 'Proposal Templates', 'Template', Icons.description_outlined, [
    Fld('name', 'Template name', required: true),
    Fld('subject', 'Email subject'),
    Fld('body_html', 'Email body', type: FT.multiline),
  ], titleKey: 'name', subKeys: ['subject'], emptyText: 'No templates found.\nCreate your first patterned proposal.');

  static const emails = ModuleConfig('emails', 'Inbox & History', 'Email', Icons.mail_outline, [
    Fld('direction', 'Direction', type: FT.select, options: ['Outbound', 'Inbound']),
    Fld('to_address', 'To / From', type: FT.email, required: true),
    Fld('subject', 'Subject', required: true),
    Fld('body_html', 'Message', type: FT.multiline),
  ], titleKey: 'subject', subKeys: ['to_address'], statusKey: 'direction', emptyText: 'No emails found.');

  static const training = ModuleConfig('training', 'Training', 'Item', Icons.school_outlined, [
    Fld('kind', 'What is it?', type: FT.select, options: ['Written', 'Recording', 'Voice note']),
    Fld('title', 'Title', required: true),
    Fld('body', 'Details', type: FT.multiline),
    Fld('media_url', 'Link (Drive, YouTube, Loom)'),
    Fld('department', 'For', type: FT.select, optionsKey: 'departments_all'),
    Fld('is_pinned', 'Pinned', type: FT.select, options: ['No', 'Yes']),
  ], titleKey: 'title', subKeys: ['kind', 'department'], statusKey: 'kind', emptyText: 'Nothing posted yet.');

  static const moments = ModuleConfig('moments', 'Floor Decorum', 'Moment', Icons.self_improvement_outlined, [
    Fld('name', 'Name', required: true),
    Fld('minutes', 'Minutes', type: FT.number),
    Fld('message', 'What the floor sees', type: FT.multiline),
    Fld('tone', 'Colour', type: FT.select, options: ['Calm', 'Energetic', 'Serious']),
    Fld('is_active', 'In the menu', type: FT.select, options: ['Yes', 'No']),
  ], titleKey: 'name', subKeys: ['message'], statusKey: 'tone', emptyText: 'No moments set up.');

  // ── HR
  static const shifts = ModuleConfig('shifts', 'Shifts', 'Shift', Icons.schedule, [
    Fld('name', 'Name', required: true),
    Fld('start_time', 'Starts (HH:MM)'),
    Fld('end_time', 'Ends (HH:MM)'),
    Fld('grace_minutes', 'Grace minutes', type: FT.number),
    Fld('break_minutes', 'Break minutes', type: FT.number),
  ], titleKey: 'name', subKeys: ['start_time', 'end_time'], emptyText: 'No shifts yet.');

  static const holidays = ModuleConfig('holidays', 'Holidays', 'Holiday', Icons.beach_access_outlined, [
    Fld('name', 'Name', required: true),
    Fld('start_date', 'From (YYYY-MM-DD)'),
    Fld('end_date', 'To (YYYY-MM-DD)'),
  ], titleKey: 'name', subKeys: ['start_date', 'end_date'], emptyText: 'No holidays set.');

  static const departments = ModuleConfig('departments', 'Departments', 'Department', Icons.apartment_outlined, [
    Fld('name', 'Name', required: true),
  ], titleKey: 'name', emptyText: 'No departments.');

  static const leaveTypes = ModuleConfig('leave_types', 'Leave types', 'Leave type', Icons.category_outlined, [
    Fld('name', 'Name', required: true),
    Fld('code', 'Code'),
    Fld('annual_quota', 'Annual quota (days)', type: FT.number),
    Fld('monthly_quota', 'Monthly quota (days)', type: FT.number),
    Fld('paid', 'Pay', type: FT.select, options: ['Paid', 'Unpaid']),
  ], titleKey: 'name', subKeys: ['code', 'annual_quota'], statusKey: 'paid', emptyText: 'No leave types.');

  static const leaves = ModuleConfig('leaves', 'Leave Management', 'Leave', Icons.event_busy_outlined, [
    Fld('user', 'Employee', type: FT.select, optionsKey: 'employees', required: true),
    Fld('leave_type', 'Leave type', type: FT.select, optionsKey: 'leave_types'),
    Fld('start_date', 'From (YYYY-MM-DD)'),
    Fld('end_date', 'To (YYYY-MM-DD)'),
    Fld('reason', 'Reason', type: FT.multiline),
    Fld('status', 'Status', type: FT.select, options: ['Pending', 'Approved', 'Rejected', 'Cancelled']),
  ], titleKey: 'user', subKeys: ['leave_type', 'start_date', 'end_date'], statusKey: 'status',
      actions: [RecAction('Approve', 'status', 'Approved'), RecAction('Reject', 'status', 'Rejected')], emptyText: 'No leave requests.\nApproved paid leave is not counted as absence.');

  static const kpis = ModuleConfig('kpis', 'KPIs', 'KPI', Icons.track_changes, [
    Fld('user', 'Employee', type: FT.select, optionsKey: 'employees', required: true),
    Fld('metric', 'Metric', required: true),
    Fld('source', 'Source', type: FT.select, options: ['Typed in by hand', 'Deals closed (from Deals)', 'Revenue closed (from Deals)', 'Viewrec signups (from Viewrec)', 'Tickets resolved (from Support)', 'Days attended (from Attendance)', 'Hours worked (from Attendance)', 'On-time arrivals (from Attendance)']),
    Fld('unit', 'Unit', type: FT.select, options: ['Number', 'Amount', 'Percent']),
    Fld('target_value', 'Target', type: FT.number),
    Fld('achieved_value', 'Achieved', type: FT.number),
  ], titleKey: 'metric', subKeys: ['user', 'source'], emptyText: 'No targets set this month.');

  static const jds = ModuleConfig('jds', 'Job descriptions', 'Job description', Icons.badge_outlined, [
    Fld('user', 'Employee', type: FT.select, optionsKey: 'employees', required: true),
    Fld('title', 'Job title'),
    Fld('reports_to', 'Reports to'),
    Fld('purpose', 'Purpose', type: FT.multiline),
    Fld('responsibilities', 'Responsibilities', type: FT.multiline),
    Fld('requirements', 'Requirements', type: FT.multiline),
    Fld('tools', 'Tools'),
  ], titleKey: 'user', subKeys: ['title', 'reports_to'], emptyText: 'No job descriptions written.');

  static const breakAppeals = ModuleConfig('break_appeals', 'Break Appeals', 'Appeal', Icons.free_breakfast_outlined, [
    Fld('user', 'Employee', type: FT.select, optionsKey: 'employees'),
    Fld('minutes', 'Extra minutes', type: FT.number),
    Fld('reason', 'Reason', type: FT.multiline),
    Fld('status', 'Status', type: FT.select, options: ['Pending', 'Approved', 'Denied']),
  ], titleKey: 'user', subKeys: ['minutes', 'reason'], statusKey: 'status',
      actions: [RecAction('Approve', 'status', 'Approved'), RecAction('Deny', 'status', 'Denied')], emptyText: 'No break appeals waiting.');

  // ── Sales extras
  static const tickets = ModuleConfig('tickets', 'Support Dashboard', 'Ticket', Icons.support_agent_outlined, [
    Fld('subject', 'Subject', required: true),
    Fld('client', 'Client'),
    Fld('priority', 'Priority', type: FT.select, options: ['Low', 'Normal', 'High']),
    Fld('status', 'Status', type: FT.select, options: ['Open', 'In Progress', 'Resolved']),
    Fld('notes', 'Notes', type: FT.multiline),
  ], titleKey: 'subject', subKeys: ['client', 'priority'], statusKey: 'status', emptyText: 'No support tickets.');

  static const transferred = ModuleConfig('transferred', 'Transferred Leads', 'Transfer', Icons.swap_horiz, [
    Fld('business_name', 'Business', required: true),
    Fld('phone', 'Phone', type: FT.phone),
    Fld('from_agent', 'Handed over by', type: FT.select, optionsKey: 'agents'),
    Fld('to_closer', 'Closer', type: FT.select, optionsKey: 'closers'),
    Fld('status', 'Outcome', type: FT.select, options: ['Transferred', 'Converted', 'Lost']),
    Fld('notes', 'Notes', type: FT.multiline),
  ], titleKey: 'business_name', subKeys: ['from_agent', 'to_closer'], statusKey: 'status', emptyText: 'No leads handed to a closer yet.');

  static const categories = ModuleConfig('categories', 'Business Categories', 'Category', Icons.category_outlined, [Fld('name', 'Name', required: true)], titleKey: 'name');
  static const states = ModuleConfig('states', 'States', 'State', Icons.map_outlined, [Fld('name', 'Name', required: true)], titleKey: 'name');
  static const headlines = ModuleConfig('headlines', 'News Headlines', 'Headline', Icons.newspaper_outlined, [
    Fld('name', 'Headline', required: true),
    Fld('message', 'Details', type: FT.multiline),
  ], titleKey: 'name', subKeys: ['message']);
}
