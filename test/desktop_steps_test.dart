import 'package:flutter_test/flutter_test.dart';
import 'package:sis_attendance/desktop/steps.dart';

void main() {
  List<String> kinds(Map m) => [for (final s in stepsFor(m)) s.kind];

  test('clicks move there first, and nothing happens off the screen', () {
    expect(kinds({'t': 'click', 'x': .5, 'y': .5}), ['move', 'down', 'up']);
    expect(stepsFor({'t': 'right', 'x': .1, 'y': .1})[1].value, 1);
    expect(stepsFor({'t': 'click', 'x': 1.5, 'y': .5}), isEmpty);
    expect(stepsFor({'t': 'click'}), isEmpty);
    expect(kinds({'t': 'up'}), ['up']);
  });

  test('typing, named keys, shortcuts and scrolling', () {
    expect(kinds({'t': 'text', 'text': 'a\n'}), ['char', 'char', 'key', 'key']);
    expect(stepsFor({'t': 'key', 'key': 'Enter'}).first.value, 0x0D);
    expect(stepsFor({'t': 'shortcut', 'key': 'c'}).map((s) => s.value), [0x11, 0x43, 0x43, 0x11]);
    expect(stepsFor({'t': 'shortcut', 'key': 'q'}), isEmpty);
    expect(stepsFor({'t': 'key', 'key': 'F13'}), isEmpty);
    expect(stepsFor({'t': 'scroll', 'dy': 300}).single.value, -300);
  });
}
