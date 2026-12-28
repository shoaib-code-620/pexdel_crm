import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sis_attendance/portal/client.dart';
import 'package:sis_attendance/portal/data.dart';
import 'package:sis_attendance/portal/team.dart';

void main() {
  test('only the sample client login opens the client side', () {
    expect(isDemoClient(' Client@Northside.example ', demoClientPassword), isTrue);
    expect(isDemoClient(demoClientEmail, 'wrong'), isFalse);
  });

  test('what the client does reaches the team, and switches hide reports', () {
    final d = PortalData();
    d.answerPost(d.posts.first, 'Bigger logo');
    expect(d.requests.first.title, 'Change: New year, new smile');
    d.addRequest('Help', urgent: true);
    expect(d.requests.first.urgent, isTrue);
    d.changed(() => d.access['Google Ads'] = false);
    expect(d.shownReports.map((r) => r.name), isNot(contains('Google Ads')));
  });

  void small(WidgetTester t) {
    t.view.physicalSize = const Size(360, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  testWidgets('every client tab and menu page fits a small phone', (t) async {
    small(t);
    await t.pumpWidget(const MaterialApp(home: ClientSignIn()));
    await t.ensureVisible(find.text('Sign in'));
    await t.tap(find.text('Sign in'));
    await t.pumpAndSettle();
    expect(find.text('Hi, Northside'), findsOneWidget);
    for (final tab in ['Results', 'Talk', 'Reports', 'Chat', 'Home']) {
      await t.tap(find.text(tab).last);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: tab);
      for (var i = 0; i < 6 && tab != 'Chat'; i++) {
        await t.drag(find.byType(Scrollable).first, const Offset(0, -500));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '$tab scrolled');
      }
    }
    for (final page in ['Approvals and calendar', 'My business', 'Meetings', 'Payments', 'Shared files', 'Help and guides']) {
      await t.drag(find.byType(Scrollable).first, const Offset(0, 4000));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Menu'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text(page));
      await t.tap(find.text(page));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: page);
      await t.pageBack();
      await t.pumpAndSettle();
    }
  });

  testWidgets('every section of the team panel fits a small phone', (t) async {
    small(t);
    await t.pumpWidget(const MaterialApp(home: TeamPortal()));
    for (final s in ['Clients', 'Reports', 'Inbox', 'Templates', 'Team', 'Overview']) {
      await t.drag(find.byType(Scrollable).first, const Offset(0, 4000));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(ChoiceChip, s));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: s);
    }
  });
}
