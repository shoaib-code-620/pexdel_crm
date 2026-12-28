// The look of the approved portal mockup: lavender ground, white cards, a deep purple hero, orange-red actions.
import 'package:flutter/material.dart';
import '../theme.dart' show fontFamily, buildTheme;

const navy = Color(0xFF131A33), muted = Color(0xFF5F6785), flame = Color(0xFFDA4A0B), ember = Color(0xFFD12F27);
const softFlame = Color(0xFFFFF0E5), violet = Color(0xFF2A2060), lilac = Color(0xFFF1ECFF), mint = Color(0xFFE6F7EE);
const fire = LinearGradient(colors: [Color(0xFFDB5410), Color(0xFFD12F27)]);
const night = LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF9B4C45), Color(0xFF2A1F5C), Color(0xFF1F1747), Color(0xFF6B2162)], stops: [0, .35, .7, 1]);
const ground = BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFE3E8FF), Color(0xFFF7F8FF), Color(0xFFF5ECFF)]));

ThemeData portalTheme() {
  final base = buildTheme();
  return base.copyWith(
    scaffoldBackgroundColor: const Color(0xFFF4F4FF),
    colorScheme: base.colorScheme.copyWith(primary: flame, surface: Colors.white),
    textTheme: base.textTheme.apply(bodyColor: navy, displayColor: navy),
    cardTheme: CardThemeData(color: Colors.white, elevation: 0, margin: const EdgeInsets.symmetric(vertical: 5), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: navy, foregroundColor: Colors.white, minimumSize: const Size(0, 46), textStyle: const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w700), shape: const StadiumBorder())),
    bottomSheetTheme: base.bottomSheetTheme.copyWith(backgroundColor: Colors.white),
  );
}

void toast(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

/// A page in the portal's colours, with a back arrow.
Future<void> openPortalPage(BuildContext context, String title, Widget body) => Navigator.push(
    context,
    MaterialPageRoute(
        builder: (_) => Theme(
              data: portalTheme(),
              child: Container(
                decoration: ground,
                child: Scaffold(backgroundColor: Colors.transparent, appBar: AppBar(title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: navy))), body: SafeArea(child: body)),
              ),
            )));

/// The orange-red button.
class FireButton extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final IconData? icon;
  const FireButton(this.text, {this.onTap, this.icon, super.key});
  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onTap == null ? .5 : 1,
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: const ShapeDecoration(gradient: fire, shape: StadiumBorder()),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (icon != null) ...[Icon(icon, size: 18, color: Colors.white), const SizedBox(width: 8)],
                  Flexible(child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// The pale orange button.
class SoftButton extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  const SoftButton(this.text, {this.onTap, super.key});
  @override
  Widget build(BuildContext context) => FilledButton(style: FilledButton.styleFrom(backgroundColor: softFlame, foregroundColor: const Color(0xFFA63A0A)), onPressed: onTap, child: Text(text, textAlign: TextAlign.center));
}

class Hero1 extends StatelessWidget {
  final Widget child;
  const Hero1({required this.child, super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(gradient: night, borderRadius: BorderRadius.circular(22)),
        child: DefaultTextStyle.merge(style: const TextStyle(color: Colors.white), child: child),
      );
}

class Heading extends StatelessWidget {
  final String text;
  const Heading(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.fromLTRB(2, 16, 2, 6), child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)));
}

class _Line extends CustomPainter {
  final List<num> values;
  final Color colour;
  _Line(this.values, this.colour);
  @override
  void paint(Canvas canvas, Size size) {
    if (this.values.length < 2) return;
    final values = [for (final v in this.values) v.toDouble()];
    final top = values.reduce((a, b) => a > b ? a : b), low = values.reduce((a, b) => a < b ? a : b);
    final span = top == low ? 1 : top - low;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1), y = size.height - 4 - (size.height - 8) * (values[i] - low) / span * .85;
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(Path.from(path)..lineTo(size.width, size.height)..lineTo(0, size.height)..close(), Paint()..color = colour.withValues(alpha: .14));
    canvas.drawPath(path, Paint()..color = colour..style = PaintingStyle.stroke..strokeWidth = 2.5);
  }

  @override
  bool shouldRepaint(_Line old) => old.values != values || old.colour != colour;
}

class Spark extends StatelessWidget {
  final List<num> values;
  final Color colour;
  final double height;
  const Spark(this.values, this.colour, {this.height = 34, super.key});
  @override
  Widget build(BuildContext context) => SizedBox(height: height, width: double.infinity, child: CustomPaint(painter: _Line(values, colour)));
}

/// The sound-wave bars used on voice notes and audio summaries.
class Wave extends StatelessWidget {
  final Color colour;
  const Wave({this.colour = const Color(0xFFFF9D63), super.key});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < 28; i++)
          Container(width: 3, margin: const EdgeInsets.symmetric(horizontal: 1), height: 8.0 + (i * 7 % 17), decoration: BoxDecoration(color: colour, borderRadius: BorderRadius.circular(2))),
      ]);
}

/// Bars filled up to where the work has got to.
class Stages extends StatelessWidget {
  final List<String> names;
  final int at;
  const Stages(this.names, this.at, {super.key});
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < names.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(height: 4, decoration: BoxDecoration(color: i <= at ? flame : const Color(0xFFDDE0EE), borderRadius: BorderRadius.circular(3))),
                const SizedBox(height: 4),
                Text(names[i], style: const TextStyle(fontSize: 11)),
              ]),
            ),
          ),
      ]);
}

/// Said on every screen whose figures are made up.
class SampleTag extends StatelessWidget {
  const SampleTag({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: const Color(0xFFFFE9A8), borderRadius: BorderRadius.circular(20)),
        child: const Text('Sample data', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: navy)),
      );
}
