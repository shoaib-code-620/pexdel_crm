import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sis_attendance/huddle_screen.dart';

void main() {
  test('a touch is placed on their screen, not on the black bars', () {
    const box = Size(400, 800); // a tall phone showing a wide screen
    expect(onTheirScreen(const Offset(200, 400), box, 1600, 900), const Offset(0.5, 0.5));
    expect(onTheirScreen(const Offset(200, 20), box, 1600, 900), isNull);
    expect(onTheirScreen(const Offset(200, 400), box, 0, 0), isNull);
  });
}
