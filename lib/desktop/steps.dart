// What a message from the viewer's side means for the mouse and keyboard. No Windows calls here, so it can be tested.

/// One thing to do on the computer.
class Step {
  final String kind; // move, down, up, wheel, hwheel, key, char
  final double x, y; // 0 to 1 across the screen
  final int value; // button (0 left, 1 right), wheel amount, key code or character
  final bool press; // for key and char: down or up
  const Step(this.kind, {this.x = 0, this.y = 0, this.value = 0, this.press = true});
  @override
  String toString() => '$kind($x,$y,$value,$press)';
}

const _named = {
  'Enter': 0x0D, 'Backspace': 0x08, 'Tab': 0x09, 'Escape': 0x1B, 'Delete': 0x2E, 'Home': 0x24, 'End': 0x23,
  'ArrowLeft': 0x25, 'ArrowUp': 0x26, 'ArrowRight': 0x27, 'ArrowDown': 0x28, 'Windows': 0x5B,
};
const _control = 0x11;

List<Step> _tapKey(int code) => [Step('key', value: code), Step('key', value: code, press: false)];

List<Step> _typed(String text) => [
      for (final unit in text.replaceAll('\r\n', '\n').codeUnits)
        if (unit == 10) ..._tapKey(0x0D) else ...[Step('char', value: unit), Step('char', value: unit, press: false)],
    ];

/// Anything not understood, or off the screen, does nothing.
List<Step> stepsFor(Map action) {
  double? number(String key) => action[key] is num ? (action[key] as num).toDouble() : null;
  final x = number('x'), y = number('y');
  final onScreen = x != null && y != null && x >= 0 && x <= 1 && y >= 0 && y <= 1;
  List<Step> at(List<Step> Function(double, double) f) => onScreen ? [Step('move', x: x, y: y), ...f(x, y)] : const [];
  List<Step> click(int button) => [Step('down', value: button), Step('up', value: button)];

  switch (action['t']) {
    case 'cursor' || 'move':
      return at((_, _) => const []);
    case 'click':
      return at((_, _) => click(0));
    case 'right':
      return at((_, _) => click(1));
    case 'double':
      return at((_, _) => [...click(0), ...click(0)]);
    case 'down':
      return at((_, _) => const [Step('down')]);
    case 'up':
      return onScreen ? at((_, _) => const [Step('up')]) : const [Step('up')]; // never leave the button held
    case 'scroll':
      // the website counts down as positive, Windows counts up
      final dy = number('dy') ?? 0, dx = number('dx') ?? 0;
      return [
        if (dy != 0) Step('wheel', value: -dy.clamp(-1200, 1200).round()),
        if (dx != 0) Step('hwheel', value: dx.clamp(-1200, 1200).round()),
      ];
    case 'key':
      final key = '${action['key'] ?? ''}';
      final code = _named[key];
      if (code != null) return _tapKey(code);
      return key.runes.length == 1 ? _typed(key) : const [];
    case 'text':
      final text = '${action['text'] ?? ''}';
      return text.length > 5000 ? const [] : _typed(text);
    case 'shortcut':
      // Ctrl with one letter: copy, cut, paste, select all, undo, save
      final key = '${action['key'] ?? ''}'.toUpperCase();
      if (!const ['A', 'C', 'V', 'X', 'Z', 'S'].contains(key)) return const [];
      return [const Step('key', value: _control), ..._tapKey(key.codeUnitAt(0)), const Step('key', value: _control, press: false)];
  }
  return const [];
}
