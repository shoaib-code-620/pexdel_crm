import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sis_attendance/swipe_reply.dart';

void main() {
  testWidgets('a long pull replies, a short one does not', (t) async {
    var replies = 0;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: ListView(children: [SwipeToReply(onReply: () => replies++, child: const Align(alignment: Alignment.centerLeft, child: Text('hello')))]))));
    await t.drag(find.text('hello'), const Offset(30, 0));
    await t.pumpAndSettle();
    expect(replies, 0);
    await t.drag(find.text('hello'), const Offset(150, 0));
    await t.pumpAndSettle();
    expect(replies, 1);
  });
}
