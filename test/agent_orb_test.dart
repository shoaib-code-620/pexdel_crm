import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sis_attendance/agent_orb.dart';

void main() {
  test('the face cannot be dragged off the screen', () {
    const screen = Size(400, 800);
    expect(keptOnScreen(const Offset(-50, 2000), screen), const Offset(4, 730));
    expect(keptOnScreen(const Offset(100, 100), screen), const Offset(100, 100));
  });
}
