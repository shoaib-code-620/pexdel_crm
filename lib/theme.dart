import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

// ── Palette: warm paper, near-black ink, one loud orange, four flat pastels.
const paper = Color(0xFFF4EFE4);
const card = Color(0xFFFFFCF5);
const ink = Color(0xFF15130F);
const inkSoft = Color(0xFF2A2620);
const brand = Color(0xFFFF6B1A);
const brandDeep = Color(0xFFD4520A);
const sage = Color(0xFFD5E4BE);
const butter = Color(0xFFF5DD87);
const blush = Color(0xFFF5C7B5);
const sky = Color(0xFFC6D9F0);
const hair = Color(0x1F15130F); // hairline border

const fontFamily = 'Outfit';

/// Set by the admin shell so any page can open the drawer.
final shellKey = GlobalKey<ScaffoldState>();

final _money = NumberFormat.currency(symbol: '\$', decimalDigits: 0);
String money(num v) => _money.format(v);

const _statusTones = <Color>[Color(0xFF2F7D4F), Color(0xFFB7791F), Color(0xFF2B5FB3), Color(0xFFB83A2E), Color(0xFF6B4FA3), Color(0xFF237A86), Color(0xFF5E6470), Color(0xFFA83F73)];
const _good = Color(0xFF2F7D4F), _warn = Color(0xFFB7791F), _bad = Color(0xFFB83A2E), _info = Color(0xFF2B5FB3), _quiet = Color(0xFF5E6470);

/// Colour by meaning (green good, red bad, amber waiting, blue new/info, grey neutral).
/// Unknown words fall back to a stable colour picked from the text.
Color statusColor(String s) {
  final t = s.toLowerCase();
  bool has(List<String> w) => w.any(t.contains);
  if (has(['not interested', 'lost', 'reject', 'declin', 'absent', 'cancel', 'fail', 'charge', 'deactivat', 'overdue', 'late', 'blocked', 'suspend', 'dead', 'unpaid', 'expired'])) return _bad;
  if (has(['won', 'approv', 'active', 'present', 'paid', 'interested', 'complet', 'success', 'resolv', 'deliver', 'dispatch', 'working', 'closed', 'done', 'full', 'online'])) return _good;
  if (has(['pending', 'callback', 'call back', 'schedul', 'hold', 'progress', 'half', 'leave', 'follow', 'waiting', 'review', 'draft', 'break', 'short'])) return _warn;
  if (has(['no answer', 'new', 'open', 'info', 'sent', 'unread'])) return _info;
  if (has(['off', 'none', 'n/a', 'archiv', 'inactive'])) return _quiet;
  return _statusTones[s.codeUnits.fold(0, (a, b) => a + b) % _statusTones.length];
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: brand, primary: brand, surface: card, brightness: Brightness.light);
  const text = TextStyle(fontFamily: fontFamily, color: ink, letterSpacing: -.1);
  return ThemeData(
    useMaterial3: true,
    fontFamily: fontFamily,
    colorScheme: scheme,
    scaffoldBackgroundColor: paper,
    splashFactory: InkRipple.splashFactory,
    textTheme: ThemeData.light().textTheme.apply(fontFamily: fontFamily, bodyColor: ink, displayColor: ink),
    appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, elevation: 0, scrolledUnderElevation: 0, foregroundColor: ink, centerTitle: false, systemOverlayStyle: SystemUiOverlayStyle.dark),
    cardTheme: CardThemeData(
      color: card, elevation: 0, margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: hair)),
    ),
    dividerTheme: const DividerThemeData(color: hair, thickness: 1, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: card,
      labelStyle: text.copyWith(color: Colors.black54),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: hair)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: hair)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: ink, width: 1.6)),
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: ink, foregroundColor: paper, textStyle: const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w700, fontSize: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), minimumSize: const Size(0, 52))),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.transparent, selectedColor: ink, side: const BorderSide(color: hair),
      labelStyle: const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w600, fontSize: 13, color: ink),
      secondaryLabelStyle: const TextStyle(color: paper), checkmarkColor: paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(backgroundColor: brand, foregroundColor: ink, elevation: 0, highlightElevation: 0, extendedTextStyle: const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w800, fontSize: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: ink, width: 1.5))),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: card, showDragHandle: true, shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30)))),
    snackBarTheme: SnackBarThemeData(backgroundColor: ink, contentTextStyle: const TextStyle(fontFamily: fontFamily, color: paper), behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    listTileTheme: const ListTileThemeData(iconColor: ink),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
    }),
    dialogTheme: DialogThemeData(backgroundColor: card, surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26), side: const BorderSide(color: hair))),
    switchTheme: SwitchThemeData(trackOutlineColor: WidgetStateProperty.all(ink.withValues(alpha: .25))),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: brand),
  );
}

/// Big left-aligned page title with a square menu button.
AppBar topBar(BuildContext? context, String title, {List<Widget> actions = const []}) => AppBar(
      toolbarHeight: 72,
      automaticallyImplyLeading: false,
      titleSpacing: 16,
      title: Row(children: [
        if (context != null && (ModalRoute.of(context)?.canPop ?? false)) ...[
          _SquareBtn(icon: Icons.arrow_back_rounded, onTap: () => Navigator.maybePop(context)),
          const SizedBox(width: 14),
        ] else if (shellKey.currentState != null) ...[
          _SquareBtn(icon: Icons.menu_rounded, onTap: () => shellKey.currentState?.openDrawer()),
          const SizedBox(width: 14),
        ],
        Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -.6))),
      ]),
      actions: [...actions, const SizedBox(width: 8)],
    );

class _SquareBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _SquareBtn({required this.icon, required this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(14), onTap: () { HapticFeedback.selectionClick(); onTap(); },
        child: Container(width: 44, height: 44, decoration: BoxDecoration(border: Border.all(color: ink, width: 1.4), borderRadius: BorderRadius.circular(14)), child: Icon(icon, size: 22)),
      );
}

/// Staggered fade + rise entrance. Larger [i] appears slightly later.
class Reveal extends StatelessWidget {
  final int i;
  final Widget child;
  const Reveal(this.i, this.child, {super.key});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 380 + i * 90),
        curve: Curves.easeOutCubic,
        builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 22 * (1 - v)), child: c)),
        child: child,
      );
}

/// Flat colour block used in the bento grid.
class Tile extends StatelessWidget {
  final Color color;
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  const Tile({required this.color, required this.child, this.padding = const EdgeInsets.all(18), this.onTap, super.key});
  @override
  Widget build(BuildContext context) => Material(
        color: color, borderRadius: BorderRadius.circular(26),
        child: InkWell(borderRadius: BorderRadius.circular(26), onTap: onTap, child: Padding(padding: padding, child: child)),
      );
}

/// Dark block with a quarter-circle of orange in the corner.
class HeroCard extends StatelessWidget {
  final Widget child;
  const HeroCard({required this.child, super.key});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Container(
          color: ink,
          child: Stack(children: [
            Positioned(right: -46, top: -46, child: Container(width: 140, height: 140, decoration: const BoxDecoration(color: brand, shape: BoxShape.circle))),
            Positioned(right: 36, top: 34, child: Container(width: 18, height: 18, decoration: const BoxDecoration(color: butter, shape: BoxShape.circle))),
            Padding(padding: const EdgeInsets.all(22), child: child),
          ]),
        ),
      );
}

/// Label in tiny caps + big number. Number counts up.
class Kpi extends StatelessWidget {
  final String label;
  final num value;
  final bool isMoney;
  final String? suffix;
  final IconData icon;
  final Color color;
  const Kpi(this.label, this.value, this.icon, {this.isMoney = false, this.suffix, this.color = brandDeep, super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(22), border: Border.all(color: hair)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, color: Colors.black54, fontWeight: FontWeight.w700, letterSpacing: 1)),
          CountText(value, isMoney: isMoney, suffix: suffix, size: 24),
        ]),
      );
}

class CountText extends StatelessWidget {
  final num value;
  final bool isMoney;
  final String? suffix;
  final double size;
  final Color color;
  const CountText(this.value, {this.isMoney = false, this.suffix, this.size = 28, this.color = ink, super.key});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.toDouble()),
        duration: const Duration(milliseconds: 1000),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => FittedBox(
          fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
          child: Text(isMoney ? money(v) : '${v.abs() >= 10000 ? NumberFormat.decimalPattern().format(v.round()) : v.round()}${suffix ?? ''}',
              maxLines: 1, style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: color, letterSpacing: -size * .04, height: 1)),
        ),
      );
}

class StatusChip extends StatelessWidget {
  final String text;
  const StatusChip(this.text, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = statusColor(text);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
      decoration: BoxDecoration(border: Border.all(color: c.withValues(alpha: .45)), borderRadius: BorderRadius.circular(30)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 6, height: 6, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Flexible(child: Text(text, style: TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w700))),
      ]),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {this.trailing, super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 24, 2, 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -.4))),
          if (trailing != null) trailing!,
        ]),
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  const EmptyState(this.icon, this.text, {super.key});
  @override
  Widget build(BuildContext context) {
    final lines = text.split('\n');
    return FadeIn(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 40, 32, 32),
        child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Stack(alignment: Alignment.center, children: [
            Container(width: 104, height: 104, decoration: BoxDecoration(shape: BoxShape.circle, color: butter.withValues(alpha: .35))),
            Container(
              width: 70, height: 70,
              decoration: BoxDecoration(border: Border.all(color: ink, width: 1.4), borderRadius: BorderRadius.circular(24), color: butter),
              child: Icon(icon, size: 30, color: ink),
            ),
          ]),
          const SizedBox(height: 18),
          Text(lines.first, textAlign: TextAlign.center, style: const TextStyle(color: ink, fontWeight: FontWeight.w700, fontSize: 16, height: 1.35, letterSpacing: -.2)),
          if (lines.length > 1) Padding(padding: const EdgeInsets.only(top: 4), child: Text(lines.skip(1).join('\n'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54, height: 1.4))),
        ])),
      ),
    );
  }
}

/// Grey pulsing placeholder rows shown while a list loads from the server.
class SkeletonList extends StatefulWidget {
  final int count;
  const SkeletonList({this.count = 6, super.key});
  @override
  State<SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<SkeletonList> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _bar(double w, double h) => Container(width: w, height: h, decoration: BoxDecoration(color: ink.withValues(alpha: .08), borderRadius: BorderRadius.circular(6)));

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Opacity(
          opacity: .55 + .45 * _c.value,
          child: Column(children: [
            for (var i = 0; i < widget.count; i++)
              Container(
                margin: const EdgeInsets.symmetric(vertical: 5),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18), border: Border.all(color: hair)),
                child: Row(children: [
                  Container(width: 42, height: 42, decoration: BoxDecoration(color: ink.withValues(alpha: .08), shape: BoxShape.circle)),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_bar(150, 13), const SizedBox(height: 8), _bar(210, 10)])),
                  _bar(52, 22),
                ]),
              ),
          ]),
        ),
      );
}

/// Floating dark dock. A continuous position value drives widths, pill colour
/// and label so the selection glides instead of snapping.
class Dock extends StatelessWidget {
  final List<(IconData, String)> items;
  final int selected;
  final ValueChanged<int> onTap;
  const Dock({required this.items, required this.selected, required this.onTap, super.key});

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Container(
            height: 62, padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(31)),
            child: LayoutBuilder(builder: (context, box) {
              return TweenAnimationBuilder<double>(
                tween: Tween(end: selected.toDouble()),
                duration: const Duration(milliseconds: 380),
                curve: Curves.easeOutQuart,
                builder: (_, t, __) {
                  const extra = 1.35;
                  final weights = [for (var i = 0; i < items.length; i++) 1 + extra * (1 - (t - i).abs()).clamp(0.0, 1.0)];
                  final sum = weights.fold<double>(0, (a, b) => a + b);
                  return Row(children: [
                    for (var i = 0; i < items.length; i++)
                      SizedBox(
                        width: box.maxWidth * weights[i] / sum,
                        child: _DockItem(
                          icon: items[i].$1, label: items[i].$2,
                          a: (1 - (t - i).abs()).clamp(0.0, 1.0),
                          onTap: () { HapticFeedback.selectionClick(); onTap(i); },
                        ),
                      ),
                  ]);
                },
              );
            }),
          ),
        ),
      );
}

class _DockItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final double a; // 0..1 how selected
  final VoidCallback onTap;
  const _DockItem({required this.icon, required this.label, required this.a, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque, onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 1),
          decoration: BoxDecoration(color: brand.withValues(alpha: a), borderRadius: BorderRadius.circular(25)),
          child: ClipRect(
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 21, color: Color.lerp(Colors.white54, ink, a)),
              if (a > .55)
                Flexible(
                  child: Opacity(
                    opacity: ((a - .55) / .45).clamp(0.0, 1.0),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: Text(label, maxLines: 1, softWrap: false, overflow: TextOverflow.clip, style: const TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 12.5)),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      );
}


/// Fades and slides a child in. Use [index] to stagger rows in a list.
class FadeIn extends StatelessWidget {
  final int index;
  final Widget child;
  const FadeIn({this.index = 0, required this.child, super.key});
  @override
  Widget build(BuildContext context) {
    final delay = (index.clamp(0, 10)) * 45;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 320 + delay),
      curve: Interval(delay / (320 + delay), 1, curve: Curves.easeOutCubic),
      builder: (_, t, c) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, (1 - t) * 14), child: c)),
      child: child,
    );
  }
}

/// Round initials badge in one of the pastel tones, picked from the name.
class Avatar extends StatelessWidget {
  final String name;
  final double size;
  const Avatar(this.name, {this.size = 42, super.key});
  @override
  Widget build(BuildContext context) {
    const tones = [sage, butter, blush, sky];
    final t = name.trim();
    final parts = t.split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
    final letters = parts.isEmpty ? '?' : (parts.length == 1 ? parts[0][0] : parts[0][0] + parts[1][0]).toUpperCase();
    return Container(
      width: size, height: size, alignment: Alignment.center,
      decoration: BoxDecoration(color: tones[t.codeUnits.fold(0, (a, b) => a + b) % tones.length], shape: BoxShape.circle, border: Border.all(color: hair)),
      child: Text(letters, style: TextStyle(fontWeight: FontWeight.w800, fontSize: size * .36, color: ink, letterSpacing: -.2)),
    );
  }
}
