import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'access.dart';
import 'api/api_config.dart';
import 'api/module_plug.dart';
import 'chat_live.dart';
import 'admin.dart';
import 'crm_store.dart';
import 'dashboard.dart';
import 'employee.dart';
import 'extras.dart';
import 'floor_screens.dart';
import 'games.dart';
import 'hr.dart';
import 'models.dart';
import 'module_screen.dart';
import 'modules.dart';
import 'pages.dart';
import 'profile.dart';
import 'screens.dart';
import 'server_pages.dart';
import 'server_settings.dart';
import 'store.dart';
import 'tasks_screen.dart';
import 'areas.dart';
import 'assistant_screen.dart';
import 'data_screen.dart';
import 'huddle_screen.dart';
import 'meetings_screen.dart';
import 'portal/team.dart';
import 'theme.dart';
import 'website_extras.dart';

class NavItem {
  final String id, title, group;
  final IconData icon;
  final bool Function(AppUser u) show;
  const NavItem(this.id, this.title, this.icon, this.group, this.show);
}

bool _p(AppUser u, String perm) => u.can(perm);

/// The menu is driven by the user's permissions, like the CRM sidebar.
final navItems = <NavItem>[
  NavItem('dashboard', 'Overview', Icons.dashboard_outlined, 'MAIN', (u) => u.isAdmin && _p(u, 'overview')),
  NavItem('clock', 'Overview & Clock', Icons.timer_outlined, 'MAIN', (u) => ApiConfig.useApi ? !u.isOwner : !u.isAdmin),
  NavItem('myatt', 'My Attendance', Icons.calendar_month_outlined, 'MAIN', (u) => !u.isOwner),
  NavItem('profile', 'My Profile', Icons.person_outline, 'MAIN', (u) => true),
  NavItem('announcements', 'Announcements', Icons.campaign_outlined, 'MAIN', (u) => true),
  NavItem('notifications', 'Notifications', Icons.notifications_outlined, 'MAIN', (u) => true),
  NavItem('emails', 'Inbox & History', Icons.mail_outline, 'MAIN', (u) => _p(u, 'emails')),
  NavItem('email_templates', 'Email Templates', Icons.description_outlined, 'MAIN', (u) => _p(u, 'email_templates')),
  NavItem('chat', 'Team Chat', Icons.chat_bubble_outline, 'MAIN', (u) => _p(u, 'chat')),
  NavItem('training', 'Training', Icons.school_outlined, 'MAIN', (u) => _p(u, 'training')),
  NavItem('wallet', 'My Wallet', Icons.account_balance_wallet_outlined, 'MAIN', (u) => _p(u, 'wallet')),
  NavItem('games', 'Games', Icons.sports_esports_outlined, 'MAIN', (u) => _p(u, 'games')),
  NavItem('viewrec', 'Viewrec', Icons.how_to_reg_outlined, 'SALES', (u) => _p(u, 'viewrec')),
  NavItem('deals', 'Deals & Activity', Icons.handshake_outlined, 'SALES', (u) => _p(u, 'deals')),
  NavItem('leads', 'Leads Management', Icons.contact_phone_outlined, 'SALES', (u) => _p(u, 'leads')),
  NavItem('transferred', 'Transferred Leads', Icons.swap_horiz, 'SALES', (u) => _p(u, 'transferred_leads')),
  NavItem('history', 'Sales History', Icons.leaderboard_outlined, 'SALES', (u) => _p(u, 'sales_history')),
  NavItem('team', 'Sales Team', Icons.groups_outlined, 'SALES', (u) => _p(u, 'sales_history')),
  NavItem('tickets', 'Support Dashboard', Icons.support_agent_outlined, 'SALES', (u) => _p(u, 'support')),
  NavItem('c_Pending Sales', 'Pending Sales', Icons.hourglass_empty, 'CLIENTS', (u) => _p(u, 'clients')),
  NavItem('c_Dispatched Sales', 'Dispatched Sales', Icons.local_shipping_outlined, 'CLIENTS', (u) => _p(u, 'clients')),
  NavItem('c_Active Customer', 'Active Customers', Icons.verified_user_outlined, 'CLIENTS', (u) => _p(u, 'clients')),
  NavItem('c_On Hold', 'On Hold Clients', Icons.pause_circle_outline, 'CLIENTS', (u) => _p(u, 'clients')),
  NavItem('c_Charge Back', 'Charge back Clients', Icons.undo, 'CLIENTS', (u) => _p(u, 'clients')),
  NavItem('c_Case Study', 'Case studies', Icons.menu_book_outlined, 'CLIENTS', (u) => _p(u, 'clients')),
  NavItem('c_Deactivated', 'Deactivated Customers', Icons.block, 'CLIENTS', (u) => _p(u, 'clients')),
  NavItem('c_On Hold (Sales)', 'On Hold Clients (Sales)', Icons.pause_presentation_outlined, 'CLIENTS', (u) => _p(u, 'clients')),
  NavItem('c_Win Back', 'Win back Customers', Icons.replay, 'CLIENTS', (u) => _p(u, 'clients')),
  NavItem('attendance', 'Staff Attendance', Icons.event_available_outlined, 'HR', (u) => _p(u, 'attendance')),
  NavItem('hr_dashboard', 'HR Dashboard', Icons.insights_outlined, 'HR', (u) => _p(u, 'hr_dashboard')),
  NavItem('hr_employees', 'Employee Records', Icons.badge_outlined, 'HR', (u) => _p(u, 'hr_employees')),
  NavItem('hr_leaves', 'Leave Management', Icons.event_busy_outlined, 'HR', (u) => _p(u, 'hr_leaves')),
  NavItem('hr_appeals', 'Break Appeals', Icons.free_breakfast_outlined, 'HR', (u) => _p(u, 'hr_leaves')),
  NavItem('hr_work', 'Team Work Record', Icons.fact_check_outlined, 'HR', (u) => _p(u, 'hr_work_record')),
  NavItem('hr_reports', 'Attendance Reports', Icons.grid_on_outlined, 'HR', (u) => _p(u, 'hr_reports')),
  NavItem('hr_performance', 'JDs & KPIs', Icons.track_changes, 'HR', (u) => _p(u, 'hr_performance')),
  NavItem('hr_settings', 'HR Settings', Icons.tune, 'HR', (u) => _p(u, 'hr_settings')),
  NavItem('tasks', 'Tasks', Icons.task_alt, 'MAIN', (u) => true),
  NavItem('feedback', 'Feedback', Icons.forum_outlined, 'SYSTEM', (u) => true),
  NavItem('breaks', 'Calling Breaks', Icons.free_breakfast_outlined, 'MAIN', (u) => u.isAdmin || u.role == 'floor_manager' || u.role == 'closer' || _p(u, 'hr_leaves')),
  NavItem('search', 'Search', Icons.search, 'MAIN', (u) => true),
  NavItem('notes', 'Notepad', Icons.sticky_note_2_outlined, 'MAIN', (u) => true),
  NavItem('documents', 'My Documents', Icons.description_outlined, 'MAIN', (u) => !u.isOwner),
  NavItem('assistant', 'Ask Agent', Icons.smart_toy_outlined, 'MAIN', (u) => true),
  NavItem('huddle', 'Quick Huddle', Icons.screen_share_outlined, 'MAIN', (u) => u.can('huddle')),
  NavItem('portal', 'Client Portal', Icons.storefront_outlined, 'MAIN', (u) => true),
  NavItem('meetings', 'Meetings', Icons.groups_outlined, 'MAIN', (u) => true),
  NavItem('hierarchy', 'Hierarchy', Icons.account_tree_outlined, 'HR', (u) => _p(u, 'hr_employees')),
  NavItem('letters', 'Letters', Icons.mail_outline, 'HR', (u) => _p(u, 'hr_employees')),
  NavItem('bonuses', 'Bonuses', Icons.card_giftcard, 'HR', (u) => _p(u, 'hr_performance')),
  NavItem('incentives', 'Incentives & Shifts', Icons.emoji_events_outlined, 'HR', (u) => _p(u, 'hr_settings')),
  NavItem('accounts', 'Accounts', Icons.person_add_alt, 'SYSTEM', (u) => _p(u, 'users')),
  NavItem('companies', 'Companies', Icons.apartment, 'SYSTEM', (u) => u.isOwner),
  NavItem('downloads', 'Downloads', Icons.download_outlined, 'SYSTEM', (u) => u.isAdmin || _p(u, 'hr_reports')),
  NavItem('floor', 'Floor Tools', Icons.bolt_outlined, 'SYSTEM', (u) => u.isAdmin || u.role == 'floor_manager' || _p(u, 'hr_leaves')),
  NavItem('users', 'User Management', Icons.manage_accounts_outlined, 'SYSTEM', (u) => _p(u, 'users')),
  NavItem('moments', 'Floor Decorum', Icons.self_improvement_outlined, 'SYSTEM', (u) => _p(u, 'moments')),
  NavItem('headlines', 'News Headlines', Icons.newspaper_outlined, 'SYSTEM', (u) => _p(u, 'scoreboard_settings')),
  NavItem('categories', 'Business Categories', Icons.category_outlined, 'SYSTEM', (u) => _p(u, 'scoreboard_settings')),
  NavItem('states', 'States', Icons.map_outlined, 'SYSTEM', (u) => _p(u, 'scoreboard_settings')),
  NavItem('settings', 'System Settings', Icons.settings_outlined, 'SYSTEM', (u) => _p(u, 'global_settings') || u.isAdmin),
  NavItem('global', 'Global Settings', Icons.public, 'SYSTEM', (u) => u.isOwner || _p(u, 'global_settings')),
  NavItem('recycle', 'Recycle Bin', Icons.delete_outline, 'SYSTEM', (u) => u.isAdmin),
  NavItem('logs', 'System Logs', Icons.history, 'SYSTEM', (u) => _p(u, 'system_logs')),
];

class AdminShell extends StatefulWidget {
  final AppStore s;
  final CrmStore crm;
  const AdminShell(this.s, this.crm, {super.key});
  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  String? page;
  final Set<String> _collapsed = {}; // drawer groups the user folded away
  static const _tone = {'MAIN': butter, 'SALES': sage, 'CLIENTS': sky, 'HR': blush, 'SYSTEM': Color(0xFFE5DFD0)};

  @override
  void initState() {
    super.initState();
    widget.s.addListener(_openRequested);
    WidgetsBinding.instance.addPostFrameCallback((_) => _openRequested());
  }

  @override
  void dispose() {
    widget.s.removeListener(_openRequested);
    super.dispose();
  }

  /// A tapped push notification asks to open a section (see Push).
  void _openRequested() {
    final want = widget.s.openRequest;
    if (want == null || !mounted) return;
    widget.s.openRequest = null;
    if (visible.any((n) => n.id == want)) setState(() => page = want);
  }

  AppUser get me => widget.s.me!;
  /// Sections already connected to the server. With the server on, every other section still works,
  /// but its data stays on this phone only until its API batch is live, so it carries a LOCAL tag.
  static const _live = {'clock', 'myatt', 'announcements', 'notifications', 'profile', 'attendance'};
  bool _local(String id) => ApiConfig.useApi && !_live.contains(id) && !ModulePlug.screenIsLive(id);
  List<NavItem> get visible => navItems.where((n) => n.show(me)).toList();
  String get current => (page != null && visible.any((n) => n.id == page)) ? page! : visible.first.id;

  /// Four quick tabs for the bottom dock: the first permitted of these, then More.
  List<NavItem> get dockItems {
    const order = ['dashboard', 'clock', 'attendance', 'myatt', 'deals', 'leads', 'viewrec', 'chat'];
    final v = visible;
    return [for (final id in order) ...v.where((n) => n.id == id)].take(4).toList();
  }

  void go(String p) => setState(() => page = p);

  DateTime? _lastBack;

  /// Back goes one step up instead of closing the app: out of the dashboard editor, then
  /// to the home page, and only a second back within two seconds leaves the app.
  void _onBack(bool didPop, String cur) {
    if (didPop) return;
    if (shellKey.currentState?.isDrawerOpen ?? false) {
      shellKey.currentState!.closeDrawer();
      return;
    }
    if (dashEditing.value) {
      dashEditing.value = false;
      return;
    }
    final home = visible.first.id;
    if (cur != home) {
      go(home);
      return;
    }
    final now = DateTime.now();
    if (_lastBack != null && now.difference(_lastBack!) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }
    _lastBack = now;
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(const SnackBar(content: Text('Press back again to exit'), duration: Duration(seconds: 2)));
  }

  ModuleScreen _mod(ModuleConfig cfg, {String? title, String? lockedStatus, String? lockedKey}) {
    final u = me;
    final viewOnly = u.role == 'qa' || (cfg.id == 'team' && !(u.isAdmin || u.role == 'hr' || u.role == 'floor_manager' || u.role == 'team_lead'));
    return ModuleScreen(widget.crm, cfg, key: ValueKey('${cfg.id}$lockedStatus'), title: title, lockedStatus: lockedStatus, lockedKey: lockedKey, dyn: dynOptions(widget.s, widget.crm), who: u.name, readOnly: viewOnly, onRefresh: () => widget.s.refresh(quiet: false));
  }

  List<Widget> _employeeExtra() {
    final s = widget.s, crm = widget.crm, u = me;
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final mine = crm.list('deals').where((d) => d['created_by'] == u.name).toList();
    final won = mine.where((d) => d['status'] == 'WON').length;
    final vr = crm.list('viewrec').where((r) => r['created_by'] == u.name && '${r['createdAt']}'.startsWith(today)).length;
    final goal = crm.rules['free_signups_per_day'];
    return [
      const SectionTitle('My day'),
      Row(children: [
        if (u.can('deals')) Expanded(child: Tile(color: butter, padding: const EdgeInsets.all(16), onTap: () => go('deals'), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('MY DEALS', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.1)), const SizedBox(height: 10), CountText(mine.length, size: 30), Text('$won won', style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600))]))),
        if (u.can('deals') && u.can('viewrec')) const SizedBox(width: 10),
        if (u.can('viewrec')) Expanded(child: Tile(color: sage, padding: const EdgeInsets.all(16), onTap: () => go('viewrec'), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('VIEWREC TODAY', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.1)), const SizedBox(height: 10), CountText(vr, size: 30), Text('goal $goal a day', style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600))]))),
      ]),
      if (s.announcements.isNotEmpty) ...[
        const SectionTitle('Latest announcement'),
        Tile(color: blush, onTap: () => go('announcements'), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(s.announcements.first.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)), const SizedBox(height: 4), Text(s.announcements.first.body, maxLines: 3, overflow: TextOverflow.ellipsis)])),
      ],
    ];
  }

  Widget _page(String p) {
    final s = widget.s, crm = widget.crm, u = me;
    if (p.startsWith('c_')) {
      final item = navItems.firstWhere((n) => n.id == p);
      return _mod(Modules.deals, title: item.title, lockedStatus: p.substring(2), lockedKey: 'client_status');
    }
    // connected to the server: show the website's own figures instead of what is on the phone
    final client = s.client;
    if (p == 'portal') return const TeamPortal();
    if (s.remote && client != null) {
      // pages with their own actions, built from the developer's documented fields
      final area = areas[const {'hr_employees': 'employees', 'hr_performance': 'targets', 'team': 'performers'}[p] ?? p];
      if (area != null) return DataScreen(client, area, key: ValueKey(p));
      ServerPage server(String title, String path, Sections Function(dynamic) read, {String? note}) =>
          ServerPage(client, title, path, read, note: note, key: ValueKey(p));
      switch (p) {
        case 'huddle': return HuddleScreen(client, key: ValueKey(p));
        case 'assistant': return AssistantScreen(client, key: ValueKey(p));
        case 'meetings': return MeetingsScreen(client, key: ValueKey(p));
        case 'tasks': return TasksScreen(client, key: ValueKey(p));
        case 'feedback': return FeedbackScreen(client, key: ValueKey(p));
        case 'floor': return FloorToolsScreen(s, widget.crm, key: ValueKey(p));
        case 'hr_settings': return ServerHrSettings(s, widget.crm, key: ValueKey(p));
        case 'settings': return ServerSystemSettings(s, widget.crm, key: ValueKey(p));
        case 'chat': return LiveChatScreen(client, key: ValueKey(p));
        case 'wallet': return server('My Wallet', '/web/admin/wallet', walletPage);
        case 'hr_dashboard': return server('HR Dashboard', '/web/admin/hr/dashboard', hrDashboardPage);
        case 'hr_work': return server('Team Work Record', '/web/admin/hr/work-record', workRecordPage);
        case 'hr_reports': return server('Attendance Reports', '/web/admin/hr/reports', reportsPage);
        case 'hr_appeals': return server('Break Appeals', '/web/admin/attendance/pending-appeals', appealsPage, note: 'Approve or decline on the website.');
      }
    }
    switch (p) {
      case 'dashboard': return DashboardScreen(s, crm, go);
      case 'clock': return ClockScreen(s, extra: _employeeExtra());
      case 'myatt': return MyAttendance(s);
      case 'profile': return ProfileScreen(s, crm);
      case 'announcements':
        return u.isAdmin || u.can('users') ? AdminAnnouncements(s) : Scaffold(backgroundColor: Colors.transparent, appBar: bar(s, 'Announcements'), body: AnnouncementList(s));
      case 'notifications': return u.isAdmin ? AdminNotifications(s) : NotificationsScreen(s);
      case 'emails': return _mod(Modules.emails);
      case 'email_templates': return _mod(Modules.emailTemplates);
      case 'chat': return ChatScreen(s, crm);
      case 'training': return _mod(Modules.training);
      case 'wallet': return WalletScreen(s);
      case 'games': return GamesScreen(s, crm);
      case 'viewrec': return _mod(Modules.viewrec);
      case 'deals': return _mod(Modules.deals);
      case 'leads': return _mod(Modules.leads);
      case 'transferred': return _mod(Modules.transferred);
      case 'history': return SalesHistoryScreen(crm);
      case 'team': return _mod(Modules.team);
      case 'tickets': return _mod(Modules.tickets);
      case 'attendance': return StaffAttendanceScreen(s, crm);
      case 'hr_dashboard': return HrDashboardScreen(s, crm);
      case 'hr_employees': return EmployeeRecordsScreen(s, crm);
      case 'hr_leaves': return _mod(Modules.leaves);
      case 'hr_appeals': return _mod(Modules.breakAppeals);
      case 'global': return GlobalSettingsScreen(crm);
      case 'hr_work': return WorkRecordScreen(s, crm);
      case 'hr_reports': return ReportsScreen(s, crm);
      case 'hr_performance': return PerformanceScreen(s, crm);
      case 'hr_settings': return HrSettingsScreen(s, crm);
      case 'users': return UsersScreen(s, crm);
      case 'moments': return _mod(Modules.moments);
      case 'headlines': return _mod(Modules.headlines);
      case 'categories': return _mod(Modules.categories);
      case 'states': return _mod(Modules.states);
      case 'settings': return SettingsScreen(s, crm);
      case 'recycle': return RecycleBinScreen(crm);
      case 'logs': return LogsScreen(crm);
    }
    return const SizedBox();
  }

  Widget _tool(IconData i, String t, VoidCallback f) => InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () { Navigator.pop(context); f(); },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(children: [Icon(i, size: 20), const SizedBox(width: 14), Expanded(child: Text(t, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)))]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final cur = current;
    final dock = dockItems;
    final idx = dock.indexWhere((n) => n.id == cur);
    final groups = <String, List<NavItem>>{};
    for (final n in visible) { groups.putIfAbsent(n.group, () => []).add(n); }
    final label = me.roleLabel.isNotEmpty ? me.roleLabel : (roleLabels[me.role] ?? me.role);
    return ListenableBuilder(
      listenable: Listenable.merge([s, widget.crm]),
      builder: (_, __) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) => _onBack(didPop, cur),
        child: Scaffold(
        key: shellKey,
        extendBody: true,
        drawer: Drawer(
          backgroundColor: paper,
          width: 330,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(right: Radius.circular(34))),
          child: SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
                child: Row(children: [
                  Container(
                    width: 48, height: 48, alignment: Alignment.center,
                    decoration: BoxDecoration(color: brand, borderRadius: BorderRadius.circular(18), border: Border.all(color: ink, width: 1.5)),
                    child: Text(s.me!.name.isEmpty ? '?' : s.me!.name[0].toUpperCase(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.me!.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17, letterSpacing: -.3)),
                    Text(label.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: Colors.black54)),
                  ])),
                ]),
              ),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), children: [
                  for (final g in groups.entries) ...[
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() => _collapsed.contains(g.key) ? _collapsed.remove(g.key) : _collapsed.add(g.key)),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 20, 10, 6),
                        child: Row(children: [
                          Expanded(child: Text(g.key, style: const TextStyle(color: Colors.black45, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.8))),
                          Text('${g.value.length}', style: const TextStyle(color: Colors.black38, fontSize: 11, fontWeight: FontWeight.w700)),
                          const SizedBox(width: 4),
                          Icon(_collapsed.contains(g.key) ? Icons.keyboard_arrow_down_rounded : Icons.keyboard_arrow_up_rounded, size: 18, color: Colors.black38),
                        ]),
                      ),
                    ),
                    for (final n in g.value)
                      if (!_collapsed.contains(g.key) || cur == n.id)
                      InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          Navigator.pop(context);
                          go(n.id);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                          margin: const EdgeInsets.symmetric(vertical: 1),
                          decoration: BoxDecoration(color: cur == n.id ? ink : Colors.transparent, borderRadius: BorderRadius.circular(16)),
                          child: Row(children: [
                            Container(
                              width: 34, height: 34, alignment: Alignment.center,
                              decoration: BoxDecoration(color: cur == n.id ? brand.withValues(alpha: .18) : (_tone[g.key] ?? butter).withValues(alpha: .75), borderRadius: BorderRadius.circular(11)),
                              child: Icon(n.icon, size: 19, color: cur == n.id ? brand : ink),
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: Text(n.title, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, color: cur == n.id ? paper : ink))),
                            if (n.id == 'hr_appeals' && widget.crm.pendingAppeals > 0) Container(
                              margin: const EdgeInsets.only(right: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(color: brand, borderRadius: BorderRadius.circular(10)),
                              child: Text('${widget.crm.pendingAppeals}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
                            ),
                            if (_local(n.id)) Tooltip(
                              message: 'Saved on this phone only until the server is connected',
                              child: Container(
                                width: 8, height: 8,
                                margin: const EdgeInsets.only(right: 10),
                                decoration: BoxDecoration(color: const Color(0xFFE0A21B), shape: BoxShape.circle, border: Border.all(color: cur == n.id ? ink : paper, width: 1)),
                              ),
                            ),
                            if (cur == n.id) Container(width: 7, height: 7, decoration: const BoxDecoration(color: brand, shape: BoxShape.circle)),
                          ]),
                        ),
                      ),
                  ],
                  const Padding(padding: EdgeInsets.fromLTRB(10, 22, 10, 6), child: Text('TOOLS', style: TextStyle(color: Colors.black45, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.8))),
                  _tool(Icons.edit_note_rounded, 'Notepad', () => showNotepad(context, widget.crm)),
                  if (me.can('moments')) _tool(Icons.campaign_rounded, 'Call the floor', () => showFloorCalls(context, widget.crm, me.name)),
                  _tool(Icons.public_rounded, 'US time zones', () => showTimeZones(context)),
                  _tool(Icons.accessibility_new_rounded, 'Accessibility & display', () => showAccessibility(context, widget.crm)),
                  if (visible.any((n) => _local(n.id)))
                    const Padding(
                      padding: EdgeInsets.fromLTRB(12, 14, 12, 4),
                      child: Row(children: [
                        Icon(Icons.circle, size: 8, color: Color(0xFFE0A21B)),
                        SizedBox(width: 8),
                        Expanded(child: Text('Saved on this phone only until the server is connected', style: TextStyle(fontSize: 11.5, color: Colors.black45, height: 1.3))),
                      ]),
                    ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50), foregroundColor: ink, side: const BorderSide(color: ink, width: 1.4), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                  onPressed: () { Navigator.pop(context); s.logout(); }, icon: const Icon(Icons.logout, size: 18), label: const Text('Sign out', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ]),
          ),
        ),
        body: SafeArea(
          bottom: false,
          child: Column(children: [
            FloorBanner(widget.crm),
            Expanded(
              child: Builder(builder: (ctx) {
                // keep floating buttons above the dock
                final mq = MediaQuery.of(ctx);
                return MediaQuery(
                  data: mq.copyWith(padding: mq.padding.copyWith(bottom: 92), viewPadding: mq.viewPadding.copyWith(bottom: 92)),
                  child: AnimatedSwitcher(duration: const Duration(milliseconds: 240), child: KeyedSubtree(key: ValueKey(cur), child: _page(cur))),
                );
              }),
            ),
          ]),
        ),
        bottomNavigationBar: Dock(
          selected: idx < 0 ? dock.length : idx,
          onTap: (v) {
            HapticFeedback.selectionClick();
            v >= dock.length ? shellKey.currentState?.openDrawer() : go(dock[v].id);
          },
          items: [for (final n in dock) (n.icon, n.title.split(' ').first), (Icons.apps_rounded, 'More')],
        ),
      )),
    );
  }
}
