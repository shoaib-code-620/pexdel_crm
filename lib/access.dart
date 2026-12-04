/// Roles and menu permissions, copied from the CRM's User Management screen.
const roleLabels = <String, String>{
  'superadmin': 'Super Admin',
  'admin': 'Admin (Full Access)',
  'editor': 'Editor (Add/Edit only)',
  'floor_manager': 'Floor Manager',
  'support_manager': 'Support Manager',
  'support_agent': 'Support Agent',
  'hr': 'HR',
  'team_lead': 'Team Lead',
  'agent': 'Agent',
  'qa': 'QA',
  'closer': 'Closer',
  'web_developer': 'Web Developer',
};

class Perm {
  final String key, label, hint, group;
  const Perm(this.key, this.label, this.hint, this.group);
}

const allPerms = <Perm>[
  Perm('overview', 'Overview', 'The main dashboard with the summary figures', 'General'),
  Perm('emails', 'Communications (Inbox)', 'Send email to clients and read the replies', 'General'),
  Perm('email_templates', 'Email Templates', 'Create and edit the reusable email templates', 'General'),
  Perm('training', 'Training', 'Recordings, voice notes and written training', 'General'),
  Perm('wallet', 'My Wallet', 'What they have earned: salary and payslip', 'General'),
  Perm('netflix', 'Netflix', 'Put something on during a break', 'General'),
  Perm('games', 'Games', 'A few minutes of something that is not a call', 'General'),
  Perm('huddle', 'Quick Huddle', 'Ask a colleague to show you their screen', 'General'),
  Perm('chat', 'Team Chat', 'Internal chat with colleagues', 'General'),
  Perm('viewrec', 'Viewrec Signups', 'The free signups the floor is asked for', 'Sales'),
  Perm('deals', 'Deals & Activity', 'Log deals, edit them and send proposals', 'Sales'),
  Perm('leads', 'Leads Management', 'The lead list and its records', 'Sales'),
  Perm('transferred_leads', 'Transferred Leads', 'Leads handed from an agent to a closer', 'Sales'),
  Perm('sales_history', 'Sales History & Team', 'Past performance and the sales team', 'Sales'),
  Perm('clients', 'Client Database', 'Client lists by status', 'Sales'),
  Perm('support', 'Support Dashboard', 'Support tickets and their notes', 'Sales'),
  Perm('attendance', 'Attendance (staff report)', "Everyone's clock in records and salary", 'HR'),
  Perm('hr_dashboard', 'HR Dashboard', 'Today at a glance: who is in, who is late', 'HR'),
  Perm('hr_employees', 'Employee Records (HR)', 'Personnel files and onboarding', 'HR'),
  Perm('hr_leaves', 'Leave Management (HR)', 'Approve leave, set leave types and quotas', 'HR'),
  Perm('hr_work_record', 'Team Work Record', 'Transfers, deals won and days worked', 'HR'),
  Perm('hr_reports', 'Attendance Reports', 'The month as a sheet', 'HR'),
  Perm('hr_settings', 'HR Settings', 'Shifts, working days, holidays, departments', 'HR'),
  Perm('hr_performance', 'Job Descriptions & KPIs (HR)', 'What each person does and their targets', 'HR'),
  Perm('moments', 'Floor Decorum', 'Rush hour, breaks and prayer time', 'System'),
  Perm('scoreboard_settings', 'Scoreboard Content', 'News headlines, business categories and states', 'System'),
  Perm('scoreboard_display', 'Scoreboard Display & Branding', 'Targets, logo, colours', 'System'),
  Perm('users', 'User Management', 'Add staff, set their role and access', 'System'),
  Perm('companies', 'Companies', 'Other companies on the system (owner)', 'System'),
  Perm('system_logs', 'System Logs', 'Record of who changed what (owner)', 'System'),
  Perm('global_settings', 'Global Settings', 'Maintenance mode and branding (owner)', 'System'),
];

/// My best reading of each role's "Reset to role" defaults. The CRM's exact
/// defaults can be confirmed with the backend and changed here.
List<String> defaultPerms(String role) {
  const base = ['overview', 'wallet', 'training', 'chat', 'games', 'netflix', 'viewrec'];
  switch (role) {
    case 'agent':
    case 'web_developer':
      return [...base, 'deals', 'leads', 'transferred_leads', 'emails', 'email_templates'];
    case 'closer':
      return [...base, 'deals', 'leads', 'transferred_leads', 'emails', 'email_templates', 'clients', 'huddle'];
    case 'qa':
      return [...base, 'deals', 'leads', 'sales_history', 'hr_work_record'];
    case 'team_lead':
      return [...base, 'deals', 'leads', 'transferred_leads', 'sales_history', 'attendance', 'hr_leaves', 'hr_work_record', 'emails', 'email_templates', 'huddle'];
    case 'floor_manager':
      return [...base, 'deals', 'leads', 'transferred_leads', 'sales_history', 'attendance', 'hr_dashboard', 'hr_work_record', 'moments', 'emails', 'email_templates', 'huddle', 'clients'];
    case 'support_agent':
      return [...base, 'support', 'clients', 'emails'];
    case 'support_manager':
      return [...base, 'support', 'clients', 'emails', 'email_templates', 'deals', 'sales_history'];
    case 'editor':
      return [...base, 'deals', 'leads', 'email_templates', 'training', 'scoreboard_settings'];
    case 'hr':
      return [...base, 'attendance', 'hr_dashboard', 'hr_employees', 'hr_leaves', 'hr_work_record', 'hr_reports', 'hr_settings', 'hr_performance', 'users', 'moments'];
    default:
      return List.of(base);
  }
}
