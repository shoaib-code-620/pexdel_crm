import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sis_attendance/client_demo/app.dart';
import 'package:sis_attendance/client_demo/data.dart';

void main() {
  test('approving and asking for a change move the work along', () {
    final d = ClientData();
    final before = d.progress, design = d.work.first;
    d.approve(design);
    expect(design.status, 'Done');
    expect(d.progress, greaterThan(before));
    d.askChange('Bigger button', '', about: d.work[1]);
    expect(d.changes.first.title, 'Bigger button');
  });

  testWidgets('a client can sign in and go through every tab on a small phone', (t) async {
    t.view.physicalSize = const Size(360, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const ClientDemoApp());
    await t.tap(find.text('Sign in'));
    await t.pumpAndSettle();
    expect(find.text('Hello, Sarah'), findsOneWidget);
    for (final icon in [Icons.task_alt, Icons.edit_note_rounded, Icons.chat_bubble_outline]) {
      await t.tap(find.byIcon(icon).last);
      await t.pumpAndSettle();
    }
    expect(find.text('Write to your team'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
