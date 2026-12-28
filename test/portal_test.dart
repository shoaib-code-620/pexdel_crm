import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sis_attendance/portal/client.dart';
import 'package:sis_attendance/portal/data.dart';
import 'package:sis_attendance/portal/team.dart';
import 'package:sis_attendance/theme.dart';

void main() {
  test('only the sample client login opens the client side', () {
    expect(isDemoClient(' Client@Northside.example ', demoClientPassword), isTrue);
    expect(isDemoClient(demoClientEmail, 'wrong'), isFalse);
  });

  test('approving, asking for changes and switching reports off', () {
    final d = ClientData();
    final before = d.progress;
    d.approve(d.work.first);
    expect(d.progress, greaterThan(before));
    d.answerPost(d.posts.first, 'Bigger logo');
    expect(d.changes.first.title, 'Post: New year, new smile');
    d.changed(() => d.access['Google Ads'] = false);
    expect(d.shownReports.map((r) => r.name), isNot(contains('Google Ads')));
  });

  void small(WidgetTester t) {
    t.view.physicalSize = const Size(360, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  testWidgets('every client tab and page fits a small phone', (t) async {
    small(t);
    await t.pumpWidget(MaterialApp(theme: buildTheme(), home: const ClientSignIn()));
    await t.ensureVisible(find.text('Sign in'));
    await t.tap(find.text('Sign in'));
    await t.pumpAndSettle();
    expect(find.text('Hello, Sarah'), findsOneWidget);
    for (final icon in [Icons.home_outlined, Icons.task_alt, Icons.edit_note_rounded, Icons.chat_bubble_outline, Icons.apps_rounded]) {
      await t.tap(find.byIcon(icon).last);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: '$icon');
      if (icon == Icons.chat_bubble_outline || icon == Icons.apps_rounded) continue;
      for (var i = 0; i < 8; i++) {
        await t.drag(find.byType(Scrollable).first, const Offset(0, -500));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '$icon scrolled');
      }
    }
    for (final page in ['Results', 'Reports', 'Approvals and calendar', 'My business', 'Payments', 'Files', 'Meetings', 'Website and renewals', 'Help', 'Rate our work']) {
      await t.scrollUntilVisible(find.text(page), 120, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(find.text(page));
      await t.pumpAndSettle();
      await t.tap(find.text(page));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: page);
      for (var i = 0; i < 5; i++) {
        await t.drag(find.byType(Scrollable).last, const Offset(0, -500));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '$page scrolled');
      }
      await t.pageBack();
      await t.pumpAndSettle();
    }
  });

  testWidgets('every section of the team panel fits a small phone', (t) async {
    small(t);
    await t.pumpWidget(MaterialApp(theme: buildTheme(), home: const TeamPortal()));
    for (final s in ['Clients', 'Reports', 'Inbox', 'Templates', 'Team', 'Overview']) {
      await t.drag(find.byType(Scrollable).first, const Offset(0, 4000));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(ChoiceChip, s));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: s);
    }
  });
}
