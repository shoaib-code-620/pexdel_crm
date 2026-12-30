import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sis_attendance/api/api_client.dart';
import 'package:sis_attendance/call_host.dart';

void main() {
  testWidgets('back keeps the call, the bar returns to it, the red button ends it', (t) async {
    final navigator = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(
      navigatorKey: navigator,
      builder: (_, child) => CallHost(navigator: navigator, child: child!),
      home: const Scaffold(body: Text('home')),
    ));
    Calls.open(ApiClient(), Completer<int?>().future, video: false, name: 'Sara');
    await t.pumpAndSettle();
    expect(find.text('Calling…'), findsOneWidget);
    await t.binding.handlePopRoute(); // the phone's back button
    await t.pumpAndSettle();
    expect(find.text('Tap to return to Sara'), findsOneWidget);
    expect(find.text('home'), findsOneWidget);
    await t.tap(find.text('Tap to return to Sara'));
    await t.pumpAndSettle();
    expect(find.text('Tap to return to Sara'), findsNothing);
    await t.tap(find.byTooltip('End'));
    await t.pumpAndSettle();
    expect(Calls.current.value, isNull);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('the bar can hang up without opening the call', (t) async {
    final navigator = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(
      navigatorKey: navigator,
      builder: (_, child) => CallHost(navigator: navigator, child: child!),
      home: const Scaffold(body: Text('home')),
    ));
    Calls.open(ApiClient(), Completer<int?>().future, video: false, name: 'Sara');
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('bar Hang up')));
    await t.pumpAndSettle();
    expect(Calls.current.value, isNull);
    expect(find.text('Tap to return to Sara'), findsNothing);
  });
}
