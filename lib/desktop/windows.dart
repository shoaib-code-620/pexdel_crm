// The Windows calls: moving the mouse, pressing keys, and keeping the "you are being controlled" window on top.
import 'dart:ffi';
import 'package:ffi/ffi.dart';
import 'steps.dart';

final class _Mouse extends Struct {
  @Int32()
  external int dx;
  @Int32()
  external int dy;
  @Uint32()
  external int data;
  @Uint32()
  external int flags;
  @Uint32()
  external int time;
  @IntPtr()
  external int extra;
}

final class _Keyboard extends Struct {
  @Uint16()
  external int vk;
  @Uint16()
  external int scan;
  @Uint32()
  external int flags;
  @Uint32()
  external int time;
  @IntPtr()
  external int extra;
}

final class _Either extends Union {
  external _Mouse mouse;
  external _Keyboard keyboard;
}

final class _Input extends Struct {
  @Uint32()
  external int type;
  external _Either on;
}

final class _Rect extends Struct {
  @Int32()
  external int left;
  @Int32()
  external int top;
  @Int32()
  external int right;
  @Int32()
  external int bottom;
}

final _user32 = DynamicLibrary.open('user32.dll');
final _send = _user32.lookupFunction<Uint32 Function(Uint32, Pointer<_Input>, Int32), int Function(int, Pointer<_Input>, int)>('SendInput');
final _find = _user32.lookupFunction<IntPtr Function(Pointer<Utf16>, Pointer<Utf16>), int Function(Pointer<Utf16>, Pointer<Utf16>)>('FindWindowW');
final _show = _user32.lookupFunction<Int32 Function(IntPtr, Int32), int Function(int, int)>('ShowWindow');
final _place = _user32.lookupFunction<Int32 Function(IntPtr, IntPtr, Int32, Int32, Int32, Int32, Uint32), int Function(int, int, int, int, int, int, int)>('SetWindowPos');
final _rect = _user32.lookupFunction<Int32 Function(IntPtr, Pointer<_Rect>), int Function(int, Pointer<_Rect>)>('GetWindowRect');
final _metric = _user32.lookupFunction<Int32 Function(Int32), int Function(int)>('GetSystemMetrics');

void perform(List<Step> steps) {
  if (steps.isEmpty) return;
  final input = calloc<_Input>();
  try {
    for (final s in steps) {
      input.ref.type = 0;
      final m = input.ref.on.mouse;
      m.dx = m.dy = m.data = m.time = m.extra = m.flags = 0;
      switch (s.kind) {
        case 'move':
          m.dx = (s.x * 65535).round();
          m.dy = (s.y * 65535).round();
          m.flags = 0x8001; // absolute move on the main screen
        case 'down':
          m.flags = s.value == 1 ? 0x0008 : 0x0002;
        case 'up':
          m.flags = s.value == 1 ? 0x0010 : 0x0004;
        case 'wheel':
          m.data = s.value & 0xFFFFFFFF;
          m.flags = 0x0800;
        case 'hwheel':
          m.data = s.value & 0xFFFFFFFF;
          m.flags = 0x1000;
        case 'key' || 'char':
          input.ref.type = 1;
          final k = input.ref.on.keyboard;
          final unicode = s.kind == 'char';
          k.vk = unicode ? 0 : s.value;
          k.scan = unicode ? s.value : 0;
          // arrows, home, end and delete are "extended" keys
          final extended = !unicode && const [0x23, 0x24, 0x25, 0x26, 0x27, 0x28, 0x2E, 0x5B].contains(s.value);
          k.flags = (unicode ? 0x4 : 0) | (s.press ? 0 : 0x2) | (extended ? 0x1 : 0);
          k.time = k.extra = 0;
      }
      _send(1, input, sizeOf<_Input>());
    }
  } finally {
    calloc.free(input);
  }
}

int _appWindow() {
  final name = 'FLUTTER_RUNNER_WIN32_WINDOW'.toNativeUtf16();
  try {
    return _find(name, nullptr);
  } finally {
    calloc.free(name);
  }
}

List<int>? _before;

/// Shrinks the app into the bottom corner, above every other window, so the person can always see it and press Stop.
void pinInCorner(bool pin) {
  final window = _appWindow();
  if (window == 0) return;
  if (pin) {
    _show(window, 9); // restore if minimised
    final r = calloc<_Rect>();
    _rect(window, r);
    _before ??= [r.ref.left, r.ref.top, r.ref.right - r.ref.left, r.ref.bottom - r.ref.top];
    calloc.free(r);
    const width = 420, height = 260;
    _place(window, -1, _metric(0) - width - 16, _metric(1) - height - 64, width, height, 0x0040);
  } else if (_before != null) {
    final b = _before!;
    _before = null;
    _place(window, -2, b[0], b[1], b[2], b[3], 0x0040);
  }
}
